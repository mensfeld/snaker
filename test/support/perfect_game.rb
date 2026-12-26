# frozen_string_literal: true

module Snaker
  # Simulates the game loop while steering the snake around a Hamiltonian cycle
  # so it eats a gem every second tick until the board is full, and records the
  # exact rand() pairs and arrow keys the real game will consume. The snake
  # never enters the cell its tail leaves, so that rule is not simulated.
  module PerfectGame
    module_function

    def script(size)
      snake = (1..3).map { |i| [size, i] }
      ctx = { cycle: cycle_cells(size), snake: snake, occupied: snake.to_set,
              gems: [], keys: {}, head: 2 }
      ctx[:gem] = place(ctx)
      play_ticks(ctx)
      { 'size' => size, 'gems' => ctx[:gems], 'keys' => ctx[:keys] }
    end

    def play_ticks(ctx)
      (1..(ctx[:cycle].size * 3)).each { |tick| break unless step_ok?(ctx, tick) }
    end

    # One tick: steer, then move the snake and possibly place the next gem.
    # Returns false when the board is full and the game exits.
    def step_ok?(ctx, tick)
      cycle = ctx[:cycle]
      from = cycle[ctx[:head] % cycle.size]
      to = cycle[(ctx[:head] + 1) % cycle.size]
      record_key(ctx, tick, from, to)
      return false if ctx[:occupied].include?(to)

      ctx[:head] += 1
      advance(ctx, to, from)
      true
    end

    def record_key(ctx, tick, from, to)
      ctx[:keys][(tick - 1).to_s] = direction(from, to) if tick > 1
    end

    def advance(ctx, to, from)
      ctx[:snake] << to
      ctx[:occupied] << to
      if from == ctx[:gem]
        ctx[:gem] = place(ctx)
      else
        ctx[:occupied].delete(ctx[:snake].shift)
      end
    end

    # Emits rand pairs until one lands on a free cell, exactly like $x does.
    def place(ctx, probe = nil)
      cycle = ctx[:cycle]
      return nil if ctx[:occupied].size >= cycle.size

      probe ||= ctx[:head]
      cell = cycle[(probe + 1) % cycle.size]
      ctx[:gems] << cell
      return cell unless ctx[:occupied].include?(cell)

      place(ctx, probe + 1)
    end

    # Hamiltonian cycle: bottom row left to right, up the last column, then
    # the remaining columns right to left in a serpentine over rows 1..t-1.
    def cycle_cells(size)
      cells = (1..size).map { |c| [size, c] }
      (1...size).reverse_each { |r| cells << [r, size] }
      (1..(size - 1)).each do |col|
        rows = ((size - 1 - col).even? ? (1...size).to_a : (1...size).to_a.reverse)
        rows.each { |r| cells << [r, size - col] }
      end
      cells
    end

    def direction(from, to)
      if to[0] < from[0] then 'up'
      elsif to[0] > from[0] then 'down'
      elsif to[1] > from[1] then 'right'
      else 'left'
      end
    end
  end
end
