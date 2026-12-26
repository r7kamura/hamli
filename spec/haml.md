# Haml

Each example shows a template and its rendered HTML or the errors reported by the parser.
Some examples also show how Hamli parses the template.

## Implicit div

### Haml

```haml
.notice Hello
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

### HTML

```html
<div class="notice">Hello</div>
```

## Nested tags

### Haml

```haml
%article
  %h2 Hello
```

### Syntax tree

```text
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

### HTML

```html
<article>
<h2>Hello</h2>
</article>
```

## Escaping a local variable

### Haml

```haml
%p= greeting
```

### Local variables

```json
{"greeting":"A & B"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

### HTML

```html
<p>A &amp; B</p>
```

## Unclosed object reference

### Haml

```haml
%p[user
```

### Parse errors

```text
unclosed object reference
```

## A div

### Haml

```haml
%div
```

### Syntax tree

```text
Document
  Tag "div"
```

### HTML

```html
<div></div>
```

## Inline text

### Haml

```haml
%div a b
```

### Syntax tree

```text
Document
  Tag "div"
    Text "a b"
```

### HTML

```html
<div>a b</div>
```

## Nested divs

### Haml

```haml
%div
  %div
```

### Syntax tree

```text
Document
  Tag "div"
    Tag "div"
```

### HTML

```html
<div>
<div></div>
</div>
```

## A slash in inline text

### Haml

```haml
%p /a
```

### Syntax tree

```text
Document
  Tag "p"
    Text "/a"
```

### HTML

```html
<p>/a</p>
```

## Inline Ruby output

### Haml

```haml
%div= a
```

### Local variables

```json
{"a":"A & B"}
```

### Syntax tree

```text
Document
  Tag "div"
    Output "= a"
```

### HTML

```html
<div>A &amp; B</div>
```

## Whitespace control and nested output

### Haml

```haml
%p<>
  = a
```

### Local variables

```json
{"a": "Hello"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "= a"
```

### HTML (no trailing newline)

```html
<p>Hello</p>
```

## Escaped inline output

### Haml

```haml
%p&= a
```

### Local variables

```json
{"a":"A & B"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "&= a"
```

### HTML

```html
<p>A &amp; B</p>
```

## Unescaped inline output

### Haml

```haml
%p!= a
```

### Local variables

```json
{"a":"A & B"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "!= a"
```

### HTML

```html
<p>A & B</p>
```

## A nested Haml comment

### Haml

```haml
%div
  -# a
```

### Syntax tree

```text
Document
  Tag "div"
    HamlComment "-# a"
```

### HTML

```html
<div>
</div>
```

## Inline interpolated text

### Haml

```haml
%p== a
```

### Syntax tree

```text
Document
  Tag "p"
    Text "a"
```

### HTML

```html
<p>a</p>
```

## A space before the equals sign

### Haml

```haml
%p = a
```

### Syntax tree

```text
Document
  Tag "p"
    Text "= a"
```

### HTML

```html
<p>= a</p>
```

## An implicit div and id

### Haml

```haml
#a
```

### Syntax tree

```text
Document
  Tag "div"
    Id "#a"
```

### HTML

```html
<div id="a"></div>
```

## An implicit div and class

### Haml

```haml
.a
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".a"
```

### HTML

```html
<div class="a"></div>
```

## Class and id shortcuts

### Haml

```haml
.a#b
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".a"
    Id "#b"
```

### HTML

```html
<div class="a" id="b"></div>
```

## A hash attribute

### Haml

```haml
%div{ :a => b }
```

### Local variables

```json
{"b": "x"}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :a => b }"
```

### HTML

```html
<div a="x"></div>
```

## A nested attribute hash

### Haml

```haml
%div{ :data => { a => b } }
```

### Local variables

```json
{"a": "key", "b": "value"}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :data => { a => b } }"
```

### HTML

```html
<div data-key="value"></div>
```

## A multiline attribute hash

### Haml

```haml
%div{ :a => b,
      :c => d}
```

### Local variables

```json
{"b": "one", "d": "two"}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :a => b,\n      :c => d}"
```

### HTML

```html
<div a="one" c="two"></div>
```

## A boolean HTML attribute

### Haml

```haml
%div(a)
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a)"
      HtmlAttribute "a"
```

### HTML

```html
<div a="true"></div>
```

## A local variable attribute

### Haml

```haml
%div(a=b)
```

### Local variables

```json
{"b": "value"}
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a=b)"
      HtmlAttribute "a"
        RubyExpression "b"
```

### HTML

```html
<div a="value"></div>
```

## Two HTML attributes

### Haml

```haml
%div(key1=value1 key2=value2)
```

### Local variables

```json
{"value1": "a", "value2": "b"}
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(key1=value1 key2=value2)"
      HtmlAttribute "key1"
        RubyExpression "value1"
      HtmlAttribute "key2"
        RubyExpression "value2"
```

### HTML

```html
<div key1="a" key2="b"></div>
```

## Multiline HTML attributes

### Haml

```haml
%div(key1=value1
     key2=value2)
```

### Local variables

```json
{"value1": "a", "value2": "b"}
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(key1=value1\n     key2=value2)"
      HtmlAttribute "key1"
        RubyExpression "value1"
      HtmlAttribute "key2"
        RubyExpression "value2"
```

### HTML

```html
<div key1="a" key2="b"></div>
```

## A quoted attribute

### Haml

```haml
%div(a="b")
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a=\"b\")"
      HtmlAttribute "a"
        String "\"b\""
```

### HTML

```html
<div a="b"></div>
```

## Single quotes around HTML attribute values

### Haml

```haml
%div(a="b")
```

### Options

```json
{"attr_quote":"'"}
```

### HTML

```html
<div a='b'></div>
```

## A closing brace inside a quoted attribute

### Haml

```haml
%div(@a.b="}")
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(@a.b=\"}\")"
      HtmlAttribute "@a.b"
        String "\"}\""
```

### HTML

```html
<div @a.b="}"></div>
```

## A Ruby expression

### Haml

```haml
= a
```

### Local variables

```json
{"a": "Hi"}
```

### Syntax tree

```text
Document
  Output "= a"
```

### HTML

```html
Hi
```

## Escaped output

### Haml

```haml
&= a
```

### Local variables

```json
{"a": "<&"}
```

### Syntax tree

```text
Document
  Output "&= a"
```

### HTML

```html
&lt;&amp;
```

## Unescaped output

### Haml

```haml
!= a
```

### Local variables

```json
{"a": "<&"}
```

### Syntax tree

```text
Document
  Output "!= a"
```

### HTML

```html
<&
```

## Preserved output

### Haml

```haml
~ a
```

### Local variables

```json
{"a": "<pre>a\nb</pre>"}
```

### Syntax tree

```text
Document
  Output "~ a"
```

### HTML

```html
&lt;pre&gt;a
b&lt;/pre&gt;
```

## A silent script

### Haml

```haml
- a
```

### Local variables

```json
{"a": "Hi"}
```

### Syntax tree

```text
Document
  Control "- a"
```

### HTML

```html
```

## Continued Ruby followed by output

### Haml

```haml
- a + |
  b |
= c
```

### Local variables

```json
{"a": 1, "b": 2, "c": 3}
```

### Syntax tree

```text
Document
  Control "- a + b"
  Output "= c"
```

### HTML

```html
3
```

## An inline HTML comment

### Haml

```haml
/ a
```

### Syntax tree

```text
Document
  HtmlComment "/ a"
```

### HTML

```html
<!-- a -->
```

## A nested tag

### Haml

```haml
/
  %div a
```

### Syntax tree

```text
Document
  HtmlComment "/"
    Tag "div"
      Text "a"
```

### HTML

```html
<!--
<div>a</div>
-->
```

## A conditional comment

### Haml

```haml
/[if IE]
  %div a
```

### Syntax tree

```text
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "a"
```

### HTML

```html
<!--[if IE]>
<div>a</div>
<![endif]-->
```

## An inline Haml comment

### Haml

```haml
-# a
```

### Syntax tree

```text
Document
  HamlComment "-# a"
```

### HTML

```html
```

## An indented Haml comment

### Haml

```haml
-#
  a
    b
```

### Syntax tree

```text
Document
  HamlComment "-#\n  a\n    b"
```

### HTML

```html
```

## Plain JavaScript

### Haml

```haml
:javascript
  a
```

### Syntax tree

```text
Document
  Filter "javascript"
```

### HTML

```html
<script>
  a
</script>
```

## Plain text

### Haml

```haml
a
```

### Syntax tree

```text
Document
  Text "a"
```

### HTML

```html
a
```

## An explicit text marker

### Haml

```haml
== a
```

### Syntax tree

```text
Document
  Text "a"
```

### HTML

```html
a
```

## Interpolation followed by text

### Haml

```haml
#{a} b
```

### Local variables

```json
{"a": "A"}
```

### Syntax tree

```text
Document
  InterpolatedText "\#{a} b"
    Interpolation "\#{a}"
```

### HTML

```html
A b
```

## Interpolation after a leading backslash

### Haml

```haml
\#{a}
```

### Local variables

```json
{"a": "A"}
```

### Syntax tree

```text
Document
  InterpolatedText "\#{a}"
    Interpolation "\#{a}"
```

### HTML

```html
A
```

## A local named like an internal variable

### Haml (no trailing newline)

```haml
- _hamli_attribute_0 = 'en'
%a{title: name, lang: _hamli_attribute_0}
= _hamli_attribute_0
```

### Local variables

```json
{"name":"x"}
```

### HTML

```html
<a lang="en" title="x"></a>
en
```

## Nested tags and untrusted output

### Haml (no trailing newline)

```haml
%ul
  - items.each do |item|
    %li.row{title: item}= item
```

### Local variables

```json
{"items":["<&"]}
```

### HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

## Whitespace control across branches

### Haml (no trailing newline)

```haml
- if true
  a
- else
  b
%br>
c
```

### HTML

```html
a<br>c
```

## Interpolation inside a compact tag

### Haml (no trailing newline)

```haml
%div<
  hello
  #{name}!
  world
```

### Local variables

```json
{"name":"Ruby"}
```

### HTML

```html
<div>hello
Ruby!world</div>
```

## A duplicated attribute name

### Haml (no trailing newline)

```haml
%a{'aria-a': 2, aria: {a: 1}}
```

### HTML

```html
<a aria-a="1" aria-a="2"></a>
```

## False and nil class and id values

### Haml (no trailing newline)

```haml
%p{class: false, id: nil}
```

### HTML

```html
<p class="" id=""></p>
```

## False boolean and ordinary attributes

### Haml (no trailing newline)

```haml
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

### HTML

```html
<div custom="false" nomodule="false"></div>
```

## A dynamic HTML attribute

### Haml (no trailing newline)

```haml
%p(title="Hi #{name}")
```

### Local variables

```json
{"name":"<&"}
```

### HTML

```html
<p title="Hi &lt;&amp;"></p>
```

## Single-quoted attribute values

### Haml (no trailing newline)

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

### Local variables

```json
{"name":"Alice"}
```

### HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

## Escaped interpolation and literal backslashes

### Haml

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

### Local variables

```json
{"name":"<"}
```

### HTML

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## A continued attribute string

### Haml (no trailing newline)

```haml
%div{title: "hello
  world #{name}"}
```

### Local variables

```json
{"name":"<&"}
```

### HTML

```html
<div title="hello
world &lt;&amp;"></div>
```

## Overlapping id and data names

### Haml (no trailing newline)

```haml
%p{id: 'k', data: {a: value, a_b: 1}}
```

### Local variables

```json
{"value":"x"}
```

### HTML

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

## Shorthand and computed attributes

### Haml (no trailing newline)

```haml
.box{props}
```

### Local variables

```json
{"props":{"class":["box","large"]}}
```

### HTML

```html
<div class="box large"></div>
```

## An attribute name starting with a hash

### Haml (no trailing newline)

```haml
%p(#foo=name)
```

### Local variables

```json
{"name":"<&"}
```

### HTML

```html
<p #foo="&lt;&amp;"></p>
```

## Rescue and ensure inside an output block

### Haml (no trailing newline)

```haml
= 1.times do
  - raise 'error'
- rescue
  recovered
- ensure
  done
%p after
```

### HTML

```html
1<p>after</p>
```

## An empty else

### Haml (no trailing newline)

```haml
- if false
  a
- else
b
```

### HTML

```html
b
```

## Ruby assignments and LF line endings

### Haml (no trailing newline)

```haml
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

### HTML

```html
42
3
6
```

## Multiline plain text and LF line endings

### Haml (no trailing newline)

```haml
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

### HTML

```html
a4b

4
```

## Skipped blank lines

### Haml (no trailing newline)

```haml
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

### HTML

```html
3&#x000A;
<script>
  6
</script>
7
```

## A template literal in a second JavaScript filter

### Haml (no trailing newline)

```haml
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

### HTML

```html
<script>
  void 0;
</script>
<script>
    const text = `a
    b`;
</script>
```

## Nested JavaScript

### Haml (no trailing newline)

```haml
%div
  :javascript
    if (ok) {
      run();
    }
```

### HTML

```html
<div>
<script>
  if (ok) {
    run();
  }
</script>
</div>
```

## A multiline JavaScript interpolation

### Haml

```haml
:javascript
  x = #{[1,
    2].size};
```

### HTML

```html
<script>
  x = 2;
</script>
```

## Multiline expressions in an escaped filter

### Haml (no trailing newline)

```haml
:escaped
  <#{[1,
    2].join('&')}>
```

### HTML

```html
&lt;1&amp;2&gt;
```

## Escaped and unescaped occurrences of the same expression

### Haml

```haml
:plain
  \#{1} #{1}
```

### HTML

```html
#{1} 1

```

## An empty plain filter before a multiline expression

### Haml

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

### HTML

```html

Bar
```

## An empty plain filter between preformatted lines

### Haml (no trailing newline)

```haml
%pre
  Foo
  :plain
  Bar
```

### HTML

```html
<pre>Foo

Bar</pre>
```

## Line numbers across a Ruby filter

### Haml (no trailing newline)

```haml
:ruby
  line = __LINE__
= line
= __LINE__
```

### HTML

```html
2
4
```

## An HTML5 doctype

### Haml (no trailing newline)

```haml
!!! 5
```

### HTML

```html
<!DOCTYPE html>
```

## Multiple lines inside code

### Haml (no trailing newline)

```haml
%code
  a
  b
```

### HTML

```html
<code>a
b</code>
```

## Quotes in a literal

### Haml (no trailing newline)

```haml
= "'>\""
```

### HTML

```html
&#39;&gt;&quot;
```

## Interpolated text

### Haml (no trailing newline)

```haml
%p Hello #{name}
```

### Local variables

```json
{"name":"<Ruby>"}
```

### HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

## A trimmed tag in else and LF line endings

### Haml (no trailing newline)

```haml
- if true
  A
- else
  %b> B
```

### HTML

```html
A
```

## A conditional inside pre and LF line endings

### Haml (no trailing newline)

```haml
%pre
  A
  - if true
    B
  C
```

### HTML

```html
<pre>A
BC</pre>
```

## An empty else inside textarea and LF line endings

### Haml (no trailing newline)

```haml
%textarea
  - if true
    B
  - else
    -# empty
  C
```

### HTML

```html
<textarea>B
C</textarea>
```

## A conditional inside another branch and LF line endings

### Haml (no trailing newline)

```haml
%pre
  - if true
    - if true
      B
    - else
      D
  - else
    E
  C
```

### HTML

```html
<pre>B
C</pre>
```

## A final branch inside a compact tag and LF line endings

### Haml (no trailing newline)

```haml
%span<
  - if false
    A
  - else
    B
  C
```

### HTML

```html
<span>BC</span>
```

## A loop inside pre and LF line endings

### Haml (no trailing newline)

```haml
%pre
  - 2.times do
    %i B
  C
```

### HTML

```html
<pre><i>B</i><i>B</i>C</pre>
```

## A skipped loop inside pre and LF line endings

### Haml (no trailing newline)

```haml
%pre
  A
  - 0.times do
    B
  C
```

### HTML

```html
<pre>A
C</pre>
```

## Pipe-continued hash attributes

### Haml (no trailing newline)

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

### HTML

```html
<input type="checkbox">
<hr>
```

## Ruby operators and block parameters in multiline attributes

### Haml (no trailing newline)

```haml
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

### HTML

```html
<p title="3"></p>
```

## Trailing whitespace in joined inline text

### Haml (no trailing newline)

```haml
%p a |
  b |
```

### HTML

```html
<p>a b</p>
```

## Literal pipes and block parameters

### Haml (no trailing newline)

```haml
a|
- [1].each do |x |
  = x
```

### HTML

```html
a|
1
```

## Pipe-terminated Ruby followed by text

### Haml (no trailing newline)

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

### HTML

```html
abc
'd'
```

## Line numbers after multiline attributes in a branch

### Haml (no trailing newline)

```haml
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

### HTML

```html
<p a="2" b="4"></p>
4
```
