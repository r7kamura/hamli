# frozen_string_literal: true

module PreservationSamples
  CASES = {
    '' => '',
    "a\nb" => 'a&#x000A;b',
    "a\r\nb" => 'a&#x000A;b',
    "a\rb" => 'ab',
    "a\r\nb\rc\nd\r\n\re\n" => 'a&#x000A;bc&#x000A;d&#x000A;e',
    "a\nb\n" => 'a&#x000A;b',
    "a\r\nb\r\n" => 'a&#x000A;b',
    "a\rb\r" => 'ab',
    "a\n\r" => 'a&#x000A;',
    "\n" => '',
    "\r\n" => '',
    "\r" => '',
    "a\n\n" => 'a&#x000A;'
  }.freeze
end
