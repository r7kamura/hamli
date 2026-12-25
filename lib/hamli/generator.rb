# frozen_string_literal: true

module Hamli
  class Generator
    def initialize(rails: false, buffer: nil, save_buffer: false, use_html_safe: true)
      @use_html_safe = use_html_safe
      @rails = rails
      @buffer = buffer || (rails ? '@output_buffer' : '_buf')
      @save_buffer = save_buffer
      @prefix = rails ? "#{@buffer}.safe_concat(" : "#{@buffer} << ("
      @outer_prefix = @prefix
      @source = +''
      @line = 1
      @pending = +''
      @source << "begin; _hamli_saved_buffer = #{@buffer} if defined?(#{@buffer}); " if save_buffer
      @source << @buffer << ' = '
      @source << 'output_buffer || ' if rails && @buffer == '@output_buffer'
      @source << 'ActionView::OutputBuffer.new; ' if rails
      @buffer_initialized = rails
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
      code = "(#{source}#{"\n" if source.include?('#')})"
      code = "::Hamli::Preserver.call(#{code})" if preserve
      append_dynamic(escape ? escape_expression(code) : code, line:)
    end

    def escape_expression(code)
      @use_html_safe == false ? "::ERB::Escape.html_escape(#{code}.to_s)" : "::ERB::Util.html_escape(#{code})"
    end

    def append_attributes(expression, node)
      @template ||= node.location.source.text
      @template_variable ||= template_variable
      span = "::Hamli::Location.new(::Hamli::Source.new(#{@template_variable}), #{node.attributes.first.location.start_byte_offset}, #{node.attributes.last.location.end_byte_offset})"
      append_attribute("#{expression} { #{span} }", line: node.location.start_line)
    end

    def append_attribute_assignment(code, line:)
      return append_code(code, line:) if @prefix == @outer_prefix

      append_attribute("(#{code}; nil)", line:)
    end

    def append_attribute(expression, line:)
      return append_dynamic(expression, line:) if @prefix == @outer_prefix

      flush unless mergeable_text?(line)
      @source << @prefix << '"' unless @interpolating
      @after_code = false
      @interpolating = true
      @source << @pending.dump[1...-1] << '#{' << ("\n" * [line - @line, 0].max) << expression << '}'
      @pending.clear
      @line = [line, @line].max + expression.count("\n")
    end

    def append_dynamic(expression, line: @line)
      advance(expression, line)
      @source << @prefix << '(' << expression << ').to_s); '
    end

    def append_code(code, line: @line)
      code = "#{code}\n" if code.include?('#')
      advance(code, line)
      @source << code << '; '
      @after_code = true
    end

    def capture(buffer)
      return yield if @rails

      append_code("#{buffer} = ''.dup")
      @after_code = false
      previous = @prefix
      @prefix = "#{buffer} << ("
      yield
      append_code(buffer)
      @prefix = previous
    end

    def finish
      flush(final: true)
      @source << @buffer
      @source << "; ensure; #{@buffer} = _hamli_saved_buffer; end" if @save_buffer
      @source.prepend("#{@template_variable} = #{@template.inspect}.freeze; ") if @template
      @source
    end

    private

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

      @source << @prefix << @pending.inspect << '.freeze); '
      @pending.clear
    end
  end
end
