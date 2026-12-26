# frozen_string_literal: true

# Child-process driver: loads a snaker game file unchanged and replaces its
# outside world (stdin, sleep, rand and clear) so a scripted run is fully
# deterministic. Usage: ruby scripted_game.rb <game.rb> <script.json>. The
# script holds the board size, the gem cells rand must return, and the arrow
# key to deliver after each tick.

require 'json'

class ScriptedStdin
  ARROWS = {
    'up' => "\e[A",
    'down' => "\e[B",
    'right' => "\e[C",
    'left' => "\e[D"
  }.freeze

  def initialize
    @keys = Queue.new
    @ready = Queue.new
    @synced = false
    @current = nil
  end

  def getch
    @ready << true
    @current = @keys.pop
    @current[0]
  end

  def read_nonblock(_size)
    raise IO::EAGAINWaitReadable if @current.nil? || @current.length < 3

    @current[1..]
  end

  # Hands one key to the input thread and waits until the thread is back in
  # getch, which means the game applied the key before its next tick.
  def deliver(direction)
    unless @synced
      @ready.pop
      @synced = true
    end
    @keys << ARROWS.fetch(direction)
    @ready.pop
  end
end

class ScriptedGame
  def initialize(script)
    @cells = script['gems'].flatten
    @keys = script['keys']
    @stdin = ScriptedStdin.new
    @tick = 0
  end

  def install
    main = TOPLEVEL_BINDING.receiver
    driver = self
    main.define_singleton_method(:sleep) { |seconds| driver.tick_sleep(seconds) }
    main.define_singleton_method(:rand) { |_range = nil| driver.next_cell_value }
    main.define_singleton_method(:system) { |_command| driver.render_frame }
    $stdin = @stdin
  end

  def tick_sleep(seconds)
    @tick += 1
    puts "Delay:#{seconds}"
    direction = @keys[@tick.to_s]
    @stdin.deliver(direction) if direction
  end

  def next_cell_value
    value = @cells.shift
    abort 'the scripted gems ran out' if value.nil?

    value
  end

  def render_frame
    puts '===FRAME==='
  end
end

game_path, script_path = ARGV
script = JSON.parse(File.read(script_path))
ScriptedGame.new(script).install
Thread.abort_on_exception = true
ARGV.replace([script['size'].to_s])
load game_path
