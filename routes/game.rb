# frozen_string_literal: true

class Api
  hash_routes :api do |hr|
    hr.on 'game' do |r|
      # '/api/game/<game_id>/*'
      r.on Integer do |id|
        halt(404, 'Game does not exist') unless (game = Game[id])

        # '/api/game/<game_id>/'
        r.is do
          game_data = game.to_h(include_actions: true, logged_in_user_id: user&.id, admin: user&.admin? || false)

          game_data
        end

        # POST '/api/game/<game_id>'
        r.post do
          not_authorized! unless user
          block_if_email_conflict!(user)

          users = game.ordered_players

          # POST '/api/game/<game_id>/join'
          r.is 'join' do
            halt(400, 'Cannot join game because it is full') if users.size >= game.max_players
            halt(400, 'Cannot join because game has started') unless game.status == 'new'

            if users.size == game.max_players - 1
              # Generate a message to the game owner
              type = 'Game Full'
              user_ids = [game.user_id]
              force = true
              publish_turn(user_ids, game, r.base_url, type, force)
            elsif users.size == game.min_players - 1
              # Generate a message to the game owner
              type = 'Minimum player count reached'
              user_ids = [game.user_id]
              force = true
              publish_turn(user_ids, game, r.base_url, type, force)
            end

            GameUser.create(game: game, user: user)
            game.players(reload: true)
            game.to_h
          end

          # POST '/api/game/<game_id>/leave'
          r.is 'leave' do
            halt(400, 'Cannot leave because game has started') unless game.status == 'new'
            halt(400, 'You are not in the game') unless users.any? { |u| u.id == user.id }
            game.remove_player(user)
            game.to_h
          end

          # POST '/api/game/<game_id>/user_settings'
          r.is 'user_settings' do
            game.update_player_settings(user.id, r.params)
            game.save
            game.to_h
          end

          not_authorized! if users.none? { |u| u.id == user.id } && game.user_id != user.id

          # POST '/api/game/<game_id>/action'
          r.is 'action' do
            halt(400, 'Archived games cannot be changed.') if game.status == 'archived'
            # An unstarted game can only be started by its owner via /start. Without
            # this, any joined player could start it (and flip status to 'active')
            # just by posting an action such as a chat message.
            halt(400, 'Game has not started') if game.status == 'new'

            # A message's entity must be the sender's own id; only the game owner
            # may act for others (hotseat / master mode).
            if r.params['type'] == 'message' &&
               r.params['entity'].to_i != user.id &&
               game.user_id != user.id
              halt(403, 'You can only send messages as yourself')
            end

            acting, action, pending = nil

            DB.with_advisory_lock(:action_lock, game.id) do
              if game.settings['pin']
                action = record_pinned_action(game, user, r.params)
                if action['pending_reveal']
                  game.actions(reload: true)
                  pending = game.actions_h(include_actions: true, logged_in_user_id: user.id, include_pending: true)
                  next
                end

                meta = r.params['meta']
                active_players = meta['active_players']
                acting = users.select { |u| active_players.include?(u.id) || active_players.include?(u.name) }

                game.round = meta['round']
                game.turn = meta['turn']
                game.acting = acting.map(&:id)
                acting.delete(user)

                if game.status != 'finished' && meta['game_status'] == 'finished'
                  meta['finished_at'] = Time.now
                  meta['manually_ended'] = true unless meta.key?('manually_ended')

                  # If the game_result keys are not user ids, fix them up here
                  if meta['game_result'].keys.any? { |key| key.to_i.to_s != key }
                    meta['game_result'].transform_keys! { |name| game.players.find { |p| p.name == name }.id.to_s }
                  end
                else
                  meta['finished_at'] = nil
                  meta['manually_ended'] = nil
                end

                game.result = meta['game_result']
                game.status = meta['game_status']
                game.finished_at = meta['finished_at']
                game.manually_ended = meta['manually_ended']

                game.save
              else
                engine = Engine::Game.load(game, actions: actions_h(game))
                prev = acting_users(engine, users)
                if r.params['type'] == 'blind_bid' && engine.active_step.respond_to?(:sealed_bid_ids)
                  bid_step = engine.active_step
                end

                r.params['user'] = user.id

                # Only the server knows the priority order when the last sealed bid arrives.
                auto = bid_step ? { add_auto_actions: true } : { validate_auto_actions: true }
                engine = engine.process_action(r.params, **auto)
                halt(500, "Illegal action: #{engine.exception}") if engine.exception
                action = engine.raw_actions.last.to_h
                if bid_step
                  action = action.merge('sealed' => true)
                  action['reveals'] = bid_step.sealed_bid_ids unless bid_step.active?
                end

                Action.create(
                  game: game,
                  user: user,
                  action_id: action['id'],
                  action: action.dup,
                )

                acting = set_game_state(game, engine, users) - prev
              end
            end

            next({ actions: pending }) if pending

            other_users = users.reject { |u| u.id == user&.id }
            type, user_ids, force =
              if action['type'] == 'message'
                pinged = if action['message'].include?('@all')
                           other_users
                         else
                           other_users.select do |u|
                             action['message'].include?("@#{u.name}")
                           end
                         end
                ['Received Message', pinged.map(&:id), false]
              elsif game.status == 'finished'
                ['Game Finished', users.map(&:id), true]
              else
                ['Your Turn', acting.map(&:id), false]
              end

            publish_turn(user_ids, game, r.base_url, type, force) unless user_ids.empty?
            if action['type'] == 'blind_bid' && action['sealed']
              publish("/game/#{game.id}", id: action['id'], refresh: true)
              game.actions(reload: true)
              next game.to_h(include_actions: true, logged_in_user_id: user.id)
            end

            publish("/game/#{game.id}", **action)

            game.to_h
          end

          not_authorized! unless game.user_id == user.id

          # POST '/api/game/<game_id>/delete
          r.is 'delete' do
            game_h = game.to_h.merge(deleted: true)
            game.destroy
            game_h
          end

          # POST '/api/game/<game_id>/start
          r.is 'start' do
            engine = Engine::Game.load(game, actions: [])
            halt(400, 'Player count not supported') unless game.players.size.between?(*engine.class::PLAYER_RANGE)

            acting = set_game_state(game, engine, users)
            publish_turn(acting.map(&:id), game, r.base_url, 'Your turn', false)

            game.to_h
          end

          # POST '/api/game/<game_id>/kick
          r.is 'kick' do
            game.remove_player(r.params['id'])

            game.to_h
          end

          # POST '/api/game/<game_id>/player_order
          r.is 'player_order' do
            game.settings['player_order'] = r.params['player_order']
            game.save

            game.to_h
          end
        end
      end

      r.get do
        params = Rack::Utils.parse_query(r.query_string)
        { games: Game.home_games(user, **params) }
      end

      # POST '/api/game[/*]'
      r.post do
        not_authorized! unless user
        block_if_email_conflict!(user)

        # POST '/api/game'
        r.is do
          title = r.params['title']

          seed = r.params['seed']
          if seed
            seed = Integer(seed, exception: false)
            halt(400, 'Invalid seed') unless seed
          end

          params = {
            user: user,
            description: r.params['description'],
            min_players: r.params['min_players'],
            max_players: r.params['max_players'],
            settings: {
              seed: (seed || Random.new_seed) % (2**31),
              player_order: r.params['player_order'],
              unlisted: bool_setting(r.params['unlisted']),
              optional_rules: r.params['optional_rules'],
              auto_routing: r.params['auto_routing'],
              use_engine_v2: r.params['use_engine_v2'],
              is_async: bool_setting(r.params['async']),
            },
            title: title,
            round: 'Unstarted',
          }

          game = Game.create(params)
          GameUser.create(game: game, user: user)
          game.to_h
        end
      end
    end
  end

  def record_pinned_action(game, user, params)
    # Pinned clients run their own engine. Commit the last bid before giving that client the amounts
    # needed to resolve turn order and automatic actions. A dropped connection can retry the same bid.
    actions = game.actions(reload: true)
    last = actions.last
    action = params.merge('user' => user.id)
    action.delete('pending_reveal')
    if last&.action&.[]('pending_reveal')
      halt(400, 'Waiting for the final bidder') unless last.user_id == user.id
      return last.to_h if action['id'] == last.action_id && action['bids'] == last.action['bids']

      if action['confirm_bid'] != last.action_id || !action['meta']
        halt(400, "Retry the original bid of #{last.action['bids'].join(', ')}")
      end

      updated = last.action.to_h.merge('auto_actions' => action['auto_actions'] || [])
      updated.delete('pending_reveal')
      return last.update(action: updated).to_h
    end

    halt(400, 'Game out of sync') unless actions.size + 1 == action['id']
    if action['type'] == 'blind_bid' && action['sealed'] && action['reveals']
      action['pending_reveal'] = true
    else
      halt(400, 'Game missing metadata') unless action['meta']
    end
    Action.create(game: game, user: user, action_id: action['id'], action: action).to_h
  end

  def actions_h(game)
    game.actions(reload: true).map(&:to_h)
  end

  def bool_setting(value)
    return if value.nil?

    [true, 'true'].include?(value)
  end

  def set_game_state(game, engine, users)
    acting = acting_users(engine, users)

    game.round = engine.round.name
    game.turn = engine.turn
    game.acting = acting.map(&:id)

    if engine.finished
      game.result = engine.result
      game.finished_at = Time.now
      game.manually_ended = engine.manually_ended
      game.status = 'finished'
    else
      game.result = {}
      game.finished_at = nil
      game.manually_ended = nil
      game.status = 'active'
    end

    game.save
    acting
  end

  def acting_users(engine, users)
    active_players = engine.active_players_id
    users.select { |u| active_players.include?(u.id) }
  end

  def publish_turn(user_ids, game, url, type, force)
    return if game.settings['pin']

    MessageBus.publish(
      '/turn',
      user_ids: user_ids,
      game_id: game.id,
      game_url: "#{url}/game/#{game.id}",
      type: type,
      force: force,
    )
  end
end
