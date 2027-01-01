# frozen_string_literal: true

# Coverage runs only on Ruby 4.1. The Gemfile does not install SimpleCov on other versions
if RUBY_ENGINE == 'ruby' && RUBY_VERSION.start_with?('4.1.')
  require 'simplecov'
  SimpleCov.start do
    skip '/test/'
    enable_coverage :branch
  end
end

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'minitest/autorun'
require 'snaker/game_logic'
