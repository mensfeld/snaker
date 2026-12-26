# frozen_string_literal: true

require 'test_helper'

require 'json'
require 'rbconfig'
require 'tmpdir'

require 'support/child_process'
require 'support/perfect_game'

module Snaker
  # Runs the real game files in a child process with a scripted world
  # (see support/scripted_game.rb) and asserts on the frames the game draws.
  class GameTest < Minitest::Test
    include ChildProcess

    REPO_ROOT = File.expand_path('../..', __dir__)
    DRIVER = File.join(REPO_ROOT, 'test', 'support', 'scripted_game.rb').freeze
    GEM_CELL = "\u25C6"
    EMPTY_CELL = "\u25CB"
    CLAMPED_LEVELS = [[0, 0.3], [1, 0.28], [12, 0.06], [13, 0.05], [16, 0.05]].freeze

    def test_first_gem_skips_the_snake
      assert_first_gem_skips_the_snake('snaker.rb')
    end

    def test_first_gem_skips_the_snake_in_the_readable_copy
      assert_first_gem_skips_the_snake('snaker-sources.rb')
    end

    def test_delay_is_clamped_at_high_levels
      assert_delay_is_clamped('snaker.rb')
    end

    def test_delay_is_clamped_at_high_levels_in_the_readable_copy
      assert_delay_is_clamped('snaker-sources.rb')
    end

    def test_full_board_ends_the_game
      assert_full_board_ends_the_game('snaker.rb')
    end

    def test_full_board_ends_the_game_in_the_readable_copy
      assert_full_board_ends_the_game('snaker-sources.rb')
    end

    private

    def assert_first_gem_skips_the_snake(game)
      script = { 'size' => 12, 'gems' => [[12, 1], [1, 12]], 'keys' => {} }
      status, output = run_game(game, script)
      frames = frames_of(output)

      assert_equal 0, status
      refute_empty frames
      assert_equal [[1, 12]], gem_cells(frames.first)
      assert(frames.all? { |frame| frame.include?('Gems:0') })
    end

    def assert_delay_is_clamped(game)
      status, output = run_game(game, PerfectGame.script(14))
      delays = delays_by_level(output)

      assert_equal 0, status
      CLAMPED_LEVELS.each do |level, expected|
        assert_in_delta expected, delays.fetch(level), 0.001, "delay at level #{level}"
      end
    end

    def assert_full_board_ends_the_game(game)
      status, output = run_game(game, PerfectGame.script(12))
      frames = frames_of(output)
      last = frames.last

      assert_equal 0, status
      assert_equal 282, frames.size
      assert_includes last, 'Level:14'
      assert_includes last, 'Gems:141'
      refute_includes last, EMPTY_CELL
      refute_includes last, GEM_CELL
    end

    def run_game(game, script)
      Dir.mktmpdir('snaker-game') do |dir|
        script_path = File.join(dir, 'script.json')
        File.write(script_path, JSON.generate(script))
        pid = Process.spawn(RbConfig.ruby, DRIVER, File.join(REPO_ROOT, 'lib', game),
                            script_path, out: "#{dir}/out.log", err: "#{dir}/err.log")
        _, status = wait_for_process(pid)
        logs = "#{File.read("#{dir}/out.log")}#{File.read("#{dir}/err.log")}"
        [status.exitstatus, logs]
      end
    end

    def frames_of(output)
      output.split("===FRAME===\n")[1..] || []
    end

    def delays_by_level(output)
      delays = {}
      frames_of(output).each do |frame|
        level = frame[/Level:(\d+)/, 1]
        delay = frame[/Delay:([\d.]+)/, 1]
        delays[level.to_i] ||= delay.to_f if level && delay
      end
      delays
    end

    def gem_cells(frame)
      board = frame.lines
                   .map { |line| line.delete_prefix("\r").gsub(/\e\[\d+m/, '') }
                   .reject { |line| line.strip.empty? }
      cells = []
      board.each_with_index do |line, index|
        column = line.index(GEM_CELL)
        cells << [index, column / 2] if column
      end
      cells
    end
  end
end
