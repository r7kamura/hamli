# frozen_string_literal: true

module Hamli
  class Generator
    def initialize(options = {})
      @escape_all = options[:use_html_safe] == false
      @save_buffer = options[:save_buffer]
      @source = +''
      @line = 1
      @pending = +''
      initialize_buffer(options)
    end

    def append_static(text)
      @preserve_whitespace = false
      @pending << text
    end

    def trim
      @pending.delete_suffix!("\n") unless @preserve_whitespace
      preserve_whitespace
    end

    def preserve_whitespace
      @preserve_whitespace = true
    end

    def append_expression(source, escape:, preserve: false, line: @line)
      code = source.include?('#') ? "(#{source}\n)" : "(#{source})"
      code = "::Hamli::Preserver.call(#{code})" if preserve
      append_dynamic(escape ? escape_expression(code) : code, line:)
    end

    def escape_interpolation_parts?
      @output_mode == :rails
    end

    def escape_expression(code)
      return "::ERB::Escape.html_escape(#{code}.to_s)" if @escape_all

      @output_mode == :rails ? "::Hamli::SafeHtmlEscaper.call(#{code})" : "::ERB::Util.html_escape(#{code})"
    end

    def append_attributes(expression, node)
      @template ||= node.location.source.text
      @template_variable ||= template_variable
      span = "::Hamli::Location.new(::Hamli::Source.new(#{@template_variable}), #{node.attributes.first.location.start_byte_offset}, #{node.attributes.last.location.end_byte_offset})"
      append_attribute("#{expression} { #{span} }", line: node.location.start_line)
    end

    def append_attribute_assignment(code, line:)
      return append_code(code, line:) unless interpolate_attributes?

      interpolate_attribute("(#{code}; nil)", line:)
    end

    def append_attribute(expression, line:)
      return append_dynamic(expression, line:) unless interpolate_attributes?

      interpolate_attribute(expression, line:)
    end

    def append_dynamic(expression, line: @line)
      advance(expression, line)
      @source << @prefixes.last << '(' << expression << ').to_s); '
    end

    def append_code(code, line: @line)
      code = "#{code}\n" if code.include?('#')
      advance(code, line)
      @source << code << '; '
      @after_code = true
    end

    def capture(variable)
      return yield unless @output_mode == :capture

      buffer = "#{variable}_buffer"
      flush
      @source << buffer << " = ''.dup; "
      @after_code = false
      @prefixes << "#{buffer} << ("
      begin
        yield
        flush
        @source << buffer << '; '
        @after_code = true
      ensure
        @prefixes.pop
      end
    end

    def finish
      flush(final: true)
      @source << @buffer
      @source << "; ensure; #{@buffer} = _hamli_saved_buffer; end" if @save_buffer
      @source.prepend("#{@template_variable} = #{@template.inspect}.freeze; ") if @template
      @source
    end

    private

    def initialize_buffer(options)
      if options[:rails]
        @output_mode = :rails
        @buffer = options[:buffer] || '@output_buffer'
        @prefixes = ["#{@buffer}.safe_concat("]
      else
        @output_mode = options[:disable_capture] ? :direct : :capture
        @buffer = options[:buffer] || '_buf'
        @prefixes = ["#{@buffer} << ("]
      end
      start_buffer_assignment
    end

    def start_buffer_assignment
      @source << "begin; _hamli_saved_buffer = #{@buffer} if defined?(#{@buffer}); " if @save_buffer
      @source << @buffer << ' = '
      return unless @output_mode == :rails

      @source << 'output_buffer || ' if @buffer == '@output_buffer'
      @source << 'ActionView::OutputBuffer.new; '
      @buffer_initialized = true
    end

    def interpolate_attributes?
      @after_code || @interpolating || @output_mode == :rails || @prefixes.size > 1
    end

    def interpolate_attribute(expression, line:)
      flush unless mergeable_text?(line)
      @source << @prefixes.last << '"' unless @interpolating
      @after_code = false
      @interpolating = true
      @source << @pending.dump[1...-1] << '#{' << ("\n" * [line - @line, 0].max) << expression << '}'
      @pending.clear
      @line = [line, @line].max + expression.count("\n")
    end

    def template_variable
      name = '_hamli_template'
      name = "_#{name}" while @template.include?(name) || @buffer.to_s.include?(name)
      name
    end

    def advance(code, line)
      flush
      @after_code = false
      if line > @line
        @source << ("\n" * (line - @line)) << '; '
        @line = line
      end
      @line += code.count("\n")
    end

    def mergeable_text?(line)
      newlines = @pending.count("\n")
      return true if newlines.zero?
      return false if @after_code && newlines == 1

      newlines == line - @line - (@interpolating ? 0 : 1)
    end

    def flush(final: false)
      unless @buffer_initialized
        @buffer_initialized = true
        if final
          @source << @pending.inspect << '.freeze.dup; '
          return
        end

        @source << "''.dup; "
      end

      if @interpolating
        @source << @pending.dump[1...-1] << '"); '
        @pending.clear
        @interpolating = false
        return
      end

      return if @pending.empty?

      @source << @prefixes.last << @pending.inspect << '.freeze); '
      @pending.clear
    end
  end
end
