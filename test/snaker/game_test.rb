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
    SNAKE_CELL = "\u25FC"
    CLAMPED_LEVELS = [[0, 0.3], [1, 0.28], [12, 0.06], [13, 0.05], [16, 0.05]].freeze
    SNAKE_START_CELLS = [[12, 1], [12, 2], [12, 3]].freeze
    LAST_GEM_POINTS = 104
    LOOP_KEYS = { '1' => 'up', '2' => 'left', '3' => 'down' }.freeze
    LOOP_CELLS = [[11, 3], [11, 4], [12, 3], [12, 4]].freeze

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

    def test_snake_can_move_into_the_cell_its_tail_leaves
      assert_tail_cell_is_free('snaker.rb')
    end

    def test_snake_can_move_into_the_cell_its_tail_leaves_in_the_readable_copy
      assert_tail_cell_is_free('snaker-sources.rb')
    end

    def test_growing_snake_dies_on_its_tail
      assert_growing_snake_dies_on_its_tail('snaker.rb')
    end

    def test_growing_snake_dies_on_its_tail_in_the_readable_copy
      assert_growing_snake_dies_on_its_tail('snaker-sources.rb')
    end

    def test_snake_dies_on_its_body
      assert_snake_dies_on_its_body('snaker.rb')
    end

    def test_snake_dies_on_its_body_in_the_readable_copy
      assert_snake_dies_on_its_body('snaker-sources.rb')
    end

    def test_snake_dies_on_the_wall
      assert_snake_dies_on_the_wall('snaker.rb')
    end

    def test_snake_dies_on_the_wall_in_the_readable_copy
      assert_snake_dies_on_the_wall('snaker-sources.rb')
    end

    private

    # The snake eats the gem at [12, 4] and turns in a 2x2 loop. In tick 4 its
    # head enters [12, 3] as the tail leaves it, and tick 5 runs into the wall.
    def assert_tail_cell_is_free(game)
      frames = play(game, [[12, 4], [1, 12]], LOOP_KEYS)

      assert_equal 4, frames.size
      assert_equal LOOP_CELLS, snake_cells(frames.last)
      assert_includes frames.last, 'Points:90'
    end

    # The same loop with the second gem at [11, 3]: the snake grows in tick 4,
    # so its tail stays at [12, 3].
    def assert_growing_snake_dies_on_its_tail(game)
      frames = play(game, [[12, 4], [11, 3], [1, 12]], LOOP_KEYS)

      assert_equal 3, frames.size
      assert_equal LOOP_CELLS, snake_cells(frames.last)
    end

    def assert_snake_dies_on_its_body(game)
      frames = play(game, [[1, 12]], { '1' => 'left' })

      assert_equal 1, frames.size
      assert_equal [[12, 2], [12, 3], [12, 4]], snake_cells(frames.last)
    end

    def assert_snake_dies_on_the_wall(game)
      frames = play(game, [[1, 12]], {})

      assert_equal 9, frames.size
      assert_equal [[12, 10], [12, 11], [12, 12]], snake_cells(frames.last)
    end

    def play(game, gems, keys)
      status, output = run_game(game, { 'size' => 12, 'gems' => gems, 'keys' => keys })

      assert_equal 0, status, output
      frames_of(output)
    end

    def assert_first_gem_skips_the_snake(game)
      SNAKE_START_CELLS.each { |start| assert_start_cell_skipped(game, start) }
    end

    # The gem scripted on a starting cell must be redrawn somewhere free,
    # so the first frame shows it at [1, 12] and the game never crashes.
    def assert_start_cell_skipped(game, start)
      script = { 'size' => 12, 'gems' => [start, [1, 12]], 'keys' => {} }
      status, output = run_game(game, script)
      frames = frames_of(output)
      message = "gem scripted on the start cell #{start}"

      assert_equal 0, status, message
      refute_empty frames, message
      assert_equal [[1, 12]], gem_cells(frames.first), message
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

      assert_equal 0, status
      assert_equal 282, frames.size
      assert_final_score(frames)
      assert_board_is_full(frames.last)
    end

    def assert_final_score(frames)
      assert_equal LAST_GEM_POINTS, points_of(frames.last) - points_of(frames[-2]),
                   'the last gem must be in the final score'
      assert_equal perfect_game_points, points_of(frames.last)
    end

    def assert_board_is_full(frame)
      assert_includes frame, 'Level:14'
      assert_includes frame, 'Gems:141'
      refute_includes frame, EMPTY_CELL
      refute_includes frame, GEM_CELL
    end

    # The perfect game takes one step to each of its 141 gems.
    def perfect_game_points
      (3..143).sum { |size| GameLogic.calculate_score(1, GameLogic.calculate_level(size)) }.to_i
    end

    def points_of(frame)
      frame[/Points:(\d+)/, 1].to_i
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
      cells_with(frame, GEM_CELL)
    end

    # The border uses the same symbol as the snake, so only the inside counts.
    def snake_cells(frame)
      cells_with(frame, SNAKE_CELL).select { |cell| cell.all? { |index| index.between?(1, 12) } }
    end

    def cells_with(frame, symbol)
      board_lines(frame).each_with_index.flat_map do |line, row|
        columns = line.chars.each_index.select { |index| line[index] == symbol }
        columns.map { |index| [row, index / 2] }
      end
    end

    def board_lines(frame)
      frame.lines
           .map { |line| line.delete_prefix("\r").gsub(/\e\[\d+m/, '') }
           .reject { |line| line.strip.empty? }
    end
  end
end
