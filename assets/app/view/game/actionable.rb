# frozen_string_literal: true

# backtick_javascript: true

require 'game_manager'
require 'lib/params'
require 'lib/storage'

module View
  module Game
    module Actionable
      def self.included(base)
        base.needs :game_data, default: {}, store: true
        base.needs :game, store: true
        base.needs :flash_opts, default: {}, store: true
        base.needs :confirm_opts, default: {}, store: true
        base.needs :connection, store: true, default: nil
        base.needs :user, store: true, default: nil
        base.needs :tile_selector, default: nil, store: true
        base.needs :selected_company, default: nil, store: true
        base.needs :selected_combos, default: [], store: true
        base.needs :selected_corporation, default: nil, store: true
        base.needs :app_route, default: nil, store: true
        base.needs :round_history, default: nil, store: true
        base.needs :selected_action_id, default: nil, store: true
        base.needs :show_hand, default: false, store: true
      end

      def save_user_settings(settings)
        @connection.safe_post(GameManager.url(@game_data, '/user_settings'), settings)

        @game_data['user_settings'] ||= {}
        @game_data['user_settings'].merge!(settings)
      end

      def participant?
        return @participant if defined?(@participant)

        @participant = (@game.players.map(&:id) + [@game_data['user']['id']]).include?(@user&.dig('id'))
      end

      def check_consent(entity, consenters, click, deal: nil)
        consenters = Array(consenters).uniq
        names = consenters.map(&:name).sort.join(', ')
        consenters_str = consenters.size > 1 ? "one of #{names}" : names

        log_message = "• confirmed receiving consent from #{consenters_str}"
        log_message += " to #{deal}" if deal

        log_and_click = lambda do
          process_action(Engine::Action::Log.new(entity.player, message: log_message))
          click.call
        end

        opts = {
          color: :yellow,
          click: log_and_click,
          message: "Click confirm if #{consenters_str} has already consented to #{deal || 'this action'}.",
        }
        store(:confirm_opts, opts, skip: false)
      end

      def valid_actor?(action)
        @valid_actors = @game.valid_actors(action)
        @valid_actors.any? { |actor| actor.id == @user['id'] }
      end

      def hotseat?
        @game_data[:mode] == :hotseat
      end

      def process_action(action)
        if @game.exception
          msg = 'This game is broken and cannot accept any new actions. If '\
                'this issue has not already been reported, please follow the '\
                'instructions at the top of the page to report it.'
          return store(:flash_opts, msg)
        end

        if Lib::Params['action']
          return store(:flash_opts, 'You cannot make changes while browsing history.
            Press >| to navigate to the current game action.')
        end

        if !hotseat? &&
           !action.free? &&
           participant? &&
           !valid_actor?(action)
          if Lib::Storage[@game.id]&.dig('master_mode')
            action.user = @user['id']
          else
            msg =
              if @game.active_players_id.include?(@user['id'])
                unless @valid_actors.empty?
                  "Only #{@valid_actors.map(&:name).join(' and ')} "\
                    'may perform that action. Turn on master mode under the Tools '\
                    'menu to act for others.'
                end
              else
                'Not your turn. Turn on master mode under the Tools menu to act '\
                  'for others.'
              end
            return store(:flash_opts, msg)
          end
        end

        # The local history has placeholders for the other players' unrevealed bids.
        if action.type == 'blind_bid' && @game.round.active_step.respond_to?(:sealed_bid_ids) && !hotseat? && participant?
          return submit_sealed_bid(action)
        end

        game = @game.process_action(action, add_auto_actions: true).maybe_raise!

        @game_data[:actions] << action.to_h
        store(:game_data, @game_data, skip: true)

        if game.finished
          @game_data[:result] = game.result
          @game_data[:manually_ended] = game.manually_ended
          @game_data[:status] = 'finished'
          @game_data[:game_end_reason] = game.game_end_reason
        else
          @game_data[:result] = {}
          @game_data[:status] = 'active'
          @game_data[:manually_ended] = nil
          @game_data[:game_end_reason] = nil
        end

        if hotseat?
          @game_data[:turn] = game.turn
          @game_data[:round] = game.round.name
          @game_data[:acting] = game.active_players_id
          @game_data[:updated_at] = Time.now.to_i
          Lib::Storage[@game_data[:id]] = @game_data
        elsif participant?
          json = action.to_h
          json['meta'] = pinned_meta(game) if @game_data&.dig('settings', 'pin')
          @connection.post(GameManager.url(@game_data, '/action'), json) do |data|
            if (error = data['error'])
              store(:flash_opts, "The server did not accept this action due to: #{error}... refreshing.")
              `setTimeout(function() { location.reload() }, 5000)`
            end
          end
        else
          store(
            :flash_opts,
            'You are not in this game. Moves are temporary. You can clone this game in the tools tab.',
            skip: true,
          )
        end

        clear_ui_state
        store(:game, game)
      rescue StandardError => e
        LOGGER.error(e)
        clear_ui_state
        store(:flash_opts, e.message)
        `setTimeout(function() { self['$store']('game', Opal.nil) }, 10)`
      end

      def pinned_meta(game)
        {
          game_result: game.finished ? game.result : {},
          game_status: game.finished ? 'finished' : 'active',
          manually_ended: game.manually_ended,
          active_players: game.active_players_id,
          turn: game.turn,
          round: game.round.name,
          game_end_reason: game.game_end_reason,
        }
      end

      def submit_sealed_bid(action)
        path = GameManager.url(@game_data, '/action')
        json = action.to_h
        if @game_data.dig('settings', 'pin')
          preview = @game.clone(@game.raw_actions)
          step = preview.round.active_step
          preview.process_action(json).maybe_raise!
          json = preview.raw_actions.last.merge('sealed' => true)
          if step.active?
            json['meta'] = pinned_meta(preview)
          else
            json['reveals'] = step.sealed_bid_ids
          end
        end

        @connection.safe_post(path, json) do |data|
          if json['reveals']
            # Pinned games resolve the auction in the client, once the closing bid is recorded.
            actions = data['actions'].dup
            closing = actions.pop
            game = @game.clone(actions).process_action(closing, add_auto_actions: true).maybe_raise!
            confirmation = {
              confirm_bid: closing['id'],
              meta: pinned_meta(game),
              auto_actions: game.raw_actions.last['auto_actions'],
            }
            @connection.safe_post(path, confirmation) { |updated| load_sealed_bids(updated) }
          else
            load_sealed_bids(data)
          end
        end
      end

      def load_sealed_bids(data)
        return unless GameManager.newer_game?(store['game'], data)

        clear_ui_state
        store(:game_data, data, skip: true)
        store(:game, @game.clone(data['actions']))
      end

      def clear_ui_state
        store(:selected_company, nil, skip: true)
        store(:selected_combos, [], skip: true)
        store(:selected_corporation, nil, skip: true)
        store(:tile_selector, nil, skip: true)
        store(:selected_action_id, nil, skip: true)
        store(:show_hand, false, skip: true)
      end

      def history_link(text, title, action_id = nil, style_extra = {}, as_button = false, hotkey = nil)
        route = Lib::Params.add(@app_route, 'action', action_id)

        click = lambda do
          store(:round_history, @game.round_history, skip: true) unless @round_history
          store(:round_history, nil, skip: true) unless action_id
          store(:app_route, route)
          clear_ui_state
        end

        props = {
          href: route,
          click: click,
          title: "#{title}#{' – hotkey: ' + hotkey if hotkey}",
          children: text,
          style: {
            margin: '0',
            textDecoration: 'none',
            **style_extra,
          },
          class: "#hist_#{hotkey}",
        }
        props[:class] += '.button_link' if as_button

        h(Link, props)
      end
    end
  end
end
