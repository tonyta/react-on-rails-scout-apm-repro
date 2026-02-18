require "bundler/setup"
require "rails/all"

Bundler.require(*Rails.groups)

module TestApp
  class Application < Rails::Application
    config.eager_load = false
  end
end

class HelloController < ActionController::Base
  protect_from_forgery with: :exception

  def index
    render plain: "Hello! It's #{ Time.current }"
  end
end
