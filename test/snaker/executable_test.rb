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
      build_gem
      install_gem
    end

    def teardown
      FileUtils.remove_entry(@work_dir)
    end

    def test_installed_command_loads_the_library_from_any_working_directory
      executable = File.join(@gems_dir, 'bin', 'snaker')

      assert_path_exists executable

      err_file = File.join(@work_dir, 'stderr.log')
      run_installed_command(executable, err_file)
      error = File.read(err_file)

      # With non-TTY stdin the game fails in its input loop, so a traceback
      # from lib/snaker.rb proves the command got past its require.
      refute_includes error, 'cannot load such file'
      assert_includes error, 'lib/snaker.rb'
    end

    private

    def build_gem
      @gem_file = "#{Gem::Specification.load(GEMSPEC).full_name}.gem"
      system(GEM_BIN, 'build', 'snaker.gemspec', chdir: REPO_ROOT, out: File::NULL, err: File::NULL)
      raise 'building the gem failed' unless File.exist?(File.join(REPO_ROOT, @gem_file))

      FileUtils.mv(File.join(REPO_ROOT, @gem_file), @work_dir)
      @gem_file = File.join(@work_dir, @gem_file)
    end

    def install_gem
      system(
        GEM_BIN, 'install', '--local', '--no-document', '--install-dir', @gems_dir, @gem_file,
        out: File::NULL, err: File::NULL
      )
      raise 'installing the gem failed' unless File.exist?(File.join(@gems_dir, 'bin', 'snaker'))
    end

    def run_installed_command(executable, err_file)
      pid = Process.spawn(
        child_env,
        RbConfig.ruby,
        executable,
        chdir: @work_dir,
        in: File::NULL,
        out: File::NULL,
        err: err_file
      )
      wait_for_process(pid)
    end

    def wait_for_process(pid)
      Timeout.timeout(RUN_TIMEOUT_SECONDS) { Process.wait2(pid) }
    rescue Timeout::Error
      terminate(pid)
      raise 'the installed snaker command did not exit in time'
    end

    def terminate(pid)
      Process.kill('KILL', pid)
      Process.wait(pid)
    rescue Errno::ESRCH
      nil
    end

    def child_env
      # The child must resolve the gem from the temporary GEM_HOME only and
      # must not inherit the test's bundler context.
      {
        'GEM_HOME' => @gems_dir,
        'GEM_PATH' => @gems_dir,
        'RUBYOPT' => nil,
        'BUNDLE_GEMFILE' => nil
      }
    end
  end
end
