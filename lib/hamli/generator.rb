# frozen_string_literal: true

module Hamli
  class Generator
    def initialize(buffer:, disable_capture:, output:, save_buffer:, use_html_safe:)
      @output = output
      @swap_buffer_on_capture = output.swap_buffer_on_capture? && !disable_capture
      @escape_all = use_html_safe == false
      @save_buffer = save_buffer
      @source = +''
      @line = 1
      @pending_text = +''
      initialize_buffer(buffer)
    end

    def append_static(text)
      @pending_newline_protected = false
      @pending_text << text
    end

    def remove_one_pending_newline
      @pending_text.delete_suffix!("\n") unless @pending_newline_protected
      protect_pending_newline
    end

    def protect_pending_newline
      @pending_newline_protected = true
    end

    def append_expression(source, escape:, preserve: false, line: @line)
      code = source.include?('#') ? "(#{source}\n)" : "(#{source})"
      code = "::Hamli::Preserver.call(#{code})" if preserve
      append_dynamic(escape ? escape_expression(code) : code, line:)
    end

    def escape_interpolated_string_parts_separately?
      @output.escape_interpolated_string_parts_separately?
    end

    def escape_expression(code)
      return "::ERB::Escape.html_escape(#{code}.to_s)" if @escape_all

      @output.escape_expression(code)
    end

    def attribute_renderer(template, escape, quote, xhtml)
      @template ||= template
      @renderer_variable ||= local_variable('_hamli_renderer')
      @renderer_assignment ||= "#{@renderer_variable} = ::Hamli::AttributeRenderer.new(#{escape}, #{quote.dump}, #{xhtml}); "
      @renderer_variable
    end

    def append_attributes(expression, node, filename)
      @template ||= node.location.source.text
      @template_variable ||= local_variable('_hamli_template')
      span = "::Hamli::Location.new(::Hamli::Source.new(#{@template_variable}), #{node.attributes.first.location.start_byte_offset}, #{node.attributes.last.location.end_byte_offset})"
      error = "::Hamli::UnsupportedFeatureError.new(#{span}, 'Nested attributes', filename: #{filename.to_s.dump})"
      append_attribute("#{expression} { #{error} }", line: node.location.start_line)
    end

    def append_attribute_assignment(code, line:)
      if can_assign_before_opening_tag?
        @source << ("\n" * [line - @line, 0].max) << code << '; '
        @line = [line, @line].max + code.count("\n")
        return
      end

      return append_code(code, line:) unless preserve_opening_tag_boundary?

      interpolate_attribute("(#{code}; nil)", line:)
    end

    def append_attribute(expression, line:)
      return append_dynamic(expression, line:) unless preserve_opening_tag_boundary?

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
      return yield unless @swap_buffer_on_capture

      buffer = "#{variable}_buffer"
      flush
      @source << buffer << " = ''.dup; "
      @prefixes << @output.append_prefix(buffer)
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
      if @state == :buffer_assignment_open
        @source << @pending_text.inspect << '.freeze.dup; '
      else
        flush
      end
      @source << @buffer
      @source << "; ensure; #{@buffer} = _hamli_saved_buffer; end" if @save_buffer
      @source.prepend(@renderer_assignment) if @renderer_assignment
      @source.prepend("#{@template_variable} = #{@template.inspect}.freeze; ") if @template
      @source
    end

    private

    def initialize_buffer(buffer)
      @buffer = buffer || @output::DEFAULT_BUFFER
      @prefixes = [@output.append_prefix(@buffer)]
      @source << "begin; _hamli_saved_buffer = #{@buffer} if defined?(#{@buffer}); " if @save_buffer
      @source << @buffer << ' = '
      if (value = @output.initial_value(@buffer))
        @source << value << '; '
        @state = :after_append
      else
        @state = :buffer_assignment_open
      end
    end

    def can_assign_before_opening_tag?
      @state == :after_code &&
        !@pending_text.include?("\n") &&
        !@output.preserve_opening_tag_boundary? &&
        @prefixes.size == 1
    end

    def preserve_opening_tag_boundary?
      @state == :after_code || @state == :attribute_string_open ||
        @output.preserve_opening_tag_boundary? || @prefixes.size > 1
    end

    def interpolate_attribute(expression, line:)
      flush unless mergeable_text?(line)
      unless @state == :attribute_string_open
        @source << @prefixes.last << '"'
        @state = :attribute_string_open
      end
      append_interpolated_text
      @source << '#{' << ("\n" * [line - @line, 0].max) << expression << '}'
      @line = [line, @line].max + expression.count("\n")
    end

    def local_variable(name)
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

      newlines == line - @line - (@state == :attribute_string_open ? 0 : 1)
    end

    def flush
      if @state == :attribute_string_open
        append_interpolated_text
        @source << '"); '
      else
        @source << "''.dup; " if @state == :buffer_assignment_open
        flush_static_text unless @pending_text.empty?
      end
      @state = :after_append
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
