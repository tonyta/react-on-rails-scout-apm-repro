puts "Before App Load"
puts "⌄" * 100
require_relative "app"
puts "⌃" * 100
puts "After App Load"

TestApp::Application.initialize!

puts
puts "ScoutApm Instrumentation Methods on ReactOnRails::Helper"
puts "=" * 100
puts ReactOnRails::Helper.instance_methods(false).grep(/scout/)
puts

puts
puts "ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript"
puts "=" * 100
puts ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript.methods(false).grep(/scout/)
puts
