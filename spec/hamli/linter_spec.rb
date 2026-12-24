# frozen_string_literal: true

require 'hamli/linter'

RSpec.describe Hamli::Linter do
  subject(:linter) { described_class.new }

  it 'reports both ID locations across nested tags without rewriting them' do
    text = "%article#post\n  %h2#post Title"
    report = linter.call(text)
    expect(report.corrected).to eq(text)
    expect(report.findings.map(&:rule)).to eq(['id-duplicate'])
  end

  it 'keeps the first ID as a secondary location' do
    duplicate = linter.call("%article#post\n  %h2#post Title").findings.first
    expect(duplicate.first_id.start_line).to eq(1)
    expect(duplicate.location.start_line).to eq(2)
    expect(duplicate.location.slice).to eq('#post')
    expect(linter.call('#post').findings).to be_empty
  end

  it 'does not infer duplicate IDs across branches or Ruby blocks' do
    text = "- if ok\n  #post\n- else\n  #post\n= capture do\n  #post\n#post"
    expect(linter.call(text).findings).to be_empty
  end

  it 'moves the ID after the classes without changing class order' do
    expect(linter.call('%article.a#post.b.c').corrected).to eq('%article.a.b.c#post')
  end

  it 'only removes explicit div with a shorthand' do
    text = "%div\n%div.a\n%div#b\n.c\n#d\n%section.e"
    expect(linter.call(text).corrected).to eq("%div\n.a\n#b\n.c\n#d\n%section.e")
  end

  it 'adds a space after output markers and leaves text and Ruby syntax alone' do
    text = "=foo( 1,2 )\n%h2=title\n%p =text\n= ok\n- x = 1"
    expect(linter.call(text).corrected).to eq("= foo( 1,2 )\n%h2= title\n%p =text\n= ok\n- x = 1")
  end

  it 'combines adjacent edits and preserves UTF-8 and CRLF on repeated runs' do
    text = "%p 投稿\r\n%div#post.card.top=名前\r\n"
    report = linter.call(text)
    expect(report.findings.map(&:rule)).to eq(%w[tag-implicit-div id-order script-space-after])
    expect(report.corrected).to eq("%p 投稿\r\n.card.top#post= 名前\r\n")
    expect(linter.call(report.corrected).findings).to be_empty
  end

  it 'reports valid lines after a parse error but skips all edits' do
    text = "%div.x{title: title}\n%h2=title"
    report = linter.call(text)
    expect(report.errors.length).to eq(1)
    expect(report.findings.map(&:rule)).to eq(['script-space-after'])
    expect(report.corrected).to eq(text)
  end

  it 'never lints or edits code in silent comments' do
    hidden = "-#\n  %div#post.card=title\n\n  =ignored"
    report = linter.call("#{hidden}\n%div#post.card/")
    expect(report.errors).to be_empty
    expect(report.findings.map(&:rule)).to eq(%w[tag-implicit-div id-order])
    expect(report.corrected).to eq("#{hidden}\n.card#post/")
  end
end
