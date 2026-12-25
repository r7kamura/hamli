# frozen_string_literal: true

RSpec.describe Hamli do
  def library_syntax_errors
    lib = File.expand_path('../lib', __dir__)
    Dir[File.join(lib, '**', '*.rb')].filter_map do |path|
      RubyVM::InstructionSequence.compile_file(path)
      nil
    rescue SyntaxError => e
      "#{path.delete_prefix("#{lib}/")}: #{e.message.lines.first.strip}"
    end
  end

  it 'uses syntax that the oldest supported Ruby can compile in every library file' do
    expect(library_syntax_errors).to be_empty
  end
end
