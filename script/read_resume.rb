# Run in a short-lived Ruby process. stdin and stdout are private files.
require "bundler/setup"
require "stringio"

def limit_memory
  unless Gem.win_platform?
    Process.setrlimit(:AS, 512 * 1024 * 1024)
    return
  end

  require "fiddle/import"
  kernel = Module.new do
    extend Fiddle::Importer
    dlload "kernel32.dll"
    extern "void* CreateJobObjectW(void*, void*)"
    extern "int SetInformationJobObject(void*, int, void*, int)"
    extern "int AssignProcessToJobObject(void*, void*)"
    extern "void* GetCurrentProcess()"
  end
  # Windows x64 JOBOBJECT_EXTENDED_LIMIT_INFORMATION, process memory flag.
  raise unless Fiddle::SIZEOF_VOIDP == 8
  job = kernel.CreateJobObjectW(nil, nil)
  limits = "\0".b * 144
  limits[16, 4] = [0x100].pack("L<")
  limits[112, 8] = [384 * 1024 * 1024].pack("Q<")
  raise if job.null? || kernel.SetInformationJobObject(job, 9, limits, limits.bytesize).zero?
  raise if kernel.AssignProcessToJobObject(job, kernel.GetCurrentProcess).zero?
end

begin
  limit_memory
  require_relative "../app/services/resumes/document"
  text = Resumes::Document.read(STDIN.binmode.read, ARGV.fetch(0))
  STDOUT.binmode.write(text)
rescue Resumes::Document::Invalid
  exit 2
rescue StandardError
  exit 3
end
