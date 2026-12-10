FROM ruby:3.4.13
ENV RACK_ENV=development OPAL_PREFORK_DISABLE=true
WORKDIR /18xx
RUN apt-get update && apt-get install -y --no-install-recommends redis-server && rm -rf /var/lib/apt/lists/*
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
RUN sed -i 's|redis://redis:6379|redis://127.0.0.1:6379|' lib/bus.rb
CMD ["bash", "preview/start"]
