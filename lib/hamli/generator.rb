# frozen_string_literal: true

module Hamli
  class Generator
    def initialize(options = {})
      @escape_all = options[:use_html_safe] == false
      @save_buffer = options[:save_buffer]
      @source = +''
      @line = 1
      @pending_text = +''
      initialize_buffer(options)
    end

    def append_static(text)
      @preserve_whitespace = false
      @pending_text << text
    end

    def trim
      @pending_text.delete_suffix!("\n") unless @preserve_whitespace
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

      @output_mode == :rails ? "::Hamli::RailsSafeHtmlEscaper.call(#{code})" : "::ERB::Util.html_escape(#{code})"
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
      @state = :after_code
    end

    def capture(variable)
      return yield unless @output_mode == :capture

      buffer = "#{variable}_buffer"
      flush
      @source << buffer << " = ''.dup; "
      @prefixes << "#{buffer} << ("
      begin
        yield
        flush
        @source << buffer << '; '
        @state = :after_code
      ensure
        @prefixes.pop
      end
    end

    def finish
      if @state == :assignment
        @source << @pending_text.inspect << '.freeze.dup; '
      else
        flush
      end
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
      if @output_mode == :rails
        @source << 'output_buffer || ' if @buffer == '@output_buffer'
        @source << 'ActionView::OutputBuffer.new; '
        @state = :output
      else
        @state = :assignment
      end
    end

    def interpolate_attributes?
      @state == :after_code || @state == :interpolation || @output_mode == :rails || @prefixes.size > 1
    end

    def interpolate_attribute(expression, line:)
      flush unless mergeable_text?(line)
      unless @state == :interpolation
        @source << @prefixes.last << '"'
        @state = :interpolation
      end
      append_interpolated_text
      @source << '#{' << ("\n" * [line - @line, 0].max) << expression << '}'
      @line = [line, @line].max + expression.count("\n")
    end

    def template_variable
      name = '_hamli_template'
      name = "_#{name}" while @template.include?(name) || @buffer.to_s.include?(name)
      name
    end

    def advance(code, line)
      flush
      if line > @line
        @source << ("\n" * (line - @line)) << '; '
        @line = line
      end
      @line += code.count("\n")
    end

    def mergeable_text?(line)
      newlines = @pending_text.count("\n")
      return true if newlines.zero?
      return false if @state == :after_code && newlines == 1

      newlines == line - @line - (@state == :interpolation ? 0 : 1)
    end

    def flush
      if @state == :interpolation
        append_interpolated_text
        @source << '"); '
      else
        @source << "''.dup; " if @state == :assignment
        flush_static_text unless @pending_text.empty?
      end
      @state = :output
    end

    def flush_static_text
      @source << @prefixes.last << @pending_text.inspect << '.freeze); '
      @pending_text.clear
    end

    def append_interpolated_text
      @source << @pending_text.dump[1...-1]
      @pending_text.clear
    end
  end
end
