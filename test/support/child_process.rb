# frozen_string_literal: true

require 'timeout'

module Snaker
  # Waiting and cleanup shared by every test that runs the game in a child
  # process, so a game that hangs fails instead of blocking the suite.
  module ChildProcess
    RUN_TIMEOUT_SECONDS = 30

    private

    def wait_for_process(pid)
      Timeout.timeout(RUN_TIMEOUT_SECONDS) { Process.wait2(pid) }
    rescue Timeout::Error
      terminate(pid)
      raise 'the snaker process did not exit in time'
    end

    def terminate(pid)
      Process.kill('KILL', pid)
      Process.wait(pid)
    rescue Errno::ESRCH
      nil
    end
  end
end
