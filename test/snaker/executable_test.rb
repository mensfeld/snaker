# frozen_string_literal: true

require 'test_helper'

require 'fileutils'
require 'rbconfig'
require 'timeout'
require 'tmpdir'

module Snaker
  class ExecutableTest < Minitest::Test
    REPO_ROOT = File.expand_path('../..', __dir__)
    GEMSPEC = File.join(REPO_ROOT, 'snaker.gemspec').freeze
    GEM_BIN = File.join(RbConfig::CONFIG['bindir'], 'gem').freeze
    RUN_TIMEOUT_SECONDS = 30

    def setup
      @work_dir = Dir.mktmpdir('snaker-executable')
      @gems_dir = File.join(@work_dir, 'gems')
    end

    def teardown
      FileUtils.remove_entry(@work_dir)
    end

    def test_installed_command_loads_the_library_from_any_working_directory
      build_and_install_gem
      executable = File.join(@gems_dir, 'bin', 'snaker')

      assert_path_exists executable

      error = run_command(executable, @gems_dir)

      # The game's input loop fails on non-TTY stdin, so Errno::ENOTTY
      # proves the command got past its require and ran the game code.
      refute_includes error, 'cannot load such file'
      assert_includes error, 'Errno::ENOTTY'
    end

    def test_checkout_command_loads_the_library_from_any_working_directory
      empty_gems_dir = File.join(@work_dir, 'empty-gems')
      FileUtils.mkdir_p(empty_gems_dir)

      error = run_command(File.join(REPO_ROOT, 'bin', 'snaker'), empty_gems_dir)

      refute_includes error, 'cannot load such file'
      assert_includes error, 'Errno::ENOTTY'
    end

    private

    def build_and_install_gem
      @gem_file = File.join(@work_dir, "#{Gem::Specification.load(GEMSPEC).full_name}.gem")
      build_gem
      install_gem
    end

    def build_gem
      system(
        GEM_BIN, 'build', 'snaker.gemspec', '--output', @gem_file,
        chdir: REPO_ROOT, out: File::NULL, err: File::NULL
      )
      raise 'building the gem failed' unless File.exist?(@gem_file)
    end

    def install_gem
      system(
        GEM_BIN, 'install', '--local', '--no-document', '--install-dir', @gems_dir, @gem_file,
        out: File::NULL, err: File::NULL
      )
      raise 'installing the gem failed' unless File.exist?(File.join(@gems_dir, 'bin', 'snaker'))
    end

    def run_command(executable, gems_dir)
      err_file = File.join(@work_dir, 'stderr.log')
      wait_for_process(spawn_command(executable, gems_dir, err_file))
      File.read(err_file)
    end

    def spawn_command(executable, gems_dir, err_file)
      Process.spawn(
        child_env(gems_dir),
        RbConfig.ruby,
        executable,
        chdir: @work_dir,
        in: File::NULL,
        out: File::NULL,
        err: err_file
      )
    end

    def wait_for_process(pid)
      Timeout.timeout(RUN_TIMEOUT_SECONDS) { Process.wait2(pid) }
    rescue Timeout::Error
      terminate(pid)
      raise 'the snaker command did not exit in time'
    end

    def terminate(pid)
      Process.kill('KILL', pid)
      Process.wait(pid)
    rescue Errno::ESRCH
      nil
    end

    def child_env(gems_dir)
      # The child must resolve gems from gems_dir only and must not inherit
      # the test's bundler context, which would put lib/ on the load path.
      {
        'GEM_HOME' => gems_dir,
        'GEM_PATH' => gems_dir,
        'RUBYOPT' => nil,
        'BUNDLE_GEMFILE' => nil
      }
    end
  end
end
