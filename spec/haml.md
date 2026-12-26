# Haml

Each example starts with a Haml template. The tree shows how Hamli parses it.
The HTML shows what the template renders. An error block lists parser diagnostics in order.
Code blocks preserve whitespace, including the final newline unless marked `no-newline`.

## Implicit div

```haml
.notice Hello
```

```json options
{"attr_quote":"'"}
```

```tree
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

```html
<div class='notice'>Hello</div>
```

## Nested tags

```haml
%article
  %h2 Hello
```

```tree
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

```html
<article>
<h2>Hello</h2>
</article>
```

## Escaping a local variable

```haml
%p= greeting
```

```json locals
{"greeting":"A & B"}
```

```tree
Document
  Tag "p"
    Output "= greeting"
```

```html
<p>A &amp; B</p>
```

## Unclosed object reference

```haml
%p[user
```

```error
unclosed object reference
```

## A div

```haml
%div
```

```tree
Document
  Tag "div"
```

```html
<div></div>
```


## Inline text

```haml
%div a b
```

```tree
Document
  Tag "div"
    Text "a b"
```

```html
<div>a b</div>
```


## Nested divs

```haml
%div
  %div
```

```tree
Document
  Tag "div"
    Tag "div"
```

```html
<div>
<div></div>
</div>
```


## A slash in inline text

```haml
%p /a
```

```tree
Document
  Tag "p"
    Text "/a"
```

```html
<p>/a</p>
```


## Inline Ruby output

```haml
%div= a
```

```json locals
{"a":"A & B"}
```

```tree
Document
  Tag "div"
    Output "= a"
```

```html
<div>A &amp; B</div>
```


## Whitespace control and nested output

```haml
%p<>
  = a
```

```tree
Document
  Tag "p"
    Output "= a"
```

## Escaped inline output

```haml
%p&= a
```

```json locals
{"a":"A & B"}
```

```tree
Document
  Tag "p"
    Output "&= a"
```

```html
<p>A &amp; B</p>
```


## Unescaped inline output

```haml
%p!= a
```

```json locals
{"a":"A & B"}
```

```tree
Document
  Tag "p"
    Output "!= a"
```

```html
<p>A & B</p>
```


## A nested Haml comment

```haml
%div
  -# a
```

```tree
Document
  Tag "div"
    HamlComment "-# a"
```

## Inline interpolated text

```haml
%p== a
```

```tree
Document
  Tag "p"
    Text "a"
```

## A space before the equals sign

```haml
%p = a
```

```tree
Document
  Tag "p"
    Text "= a"
```

## An implicit div and id

```haml
#a
```

```tree
Document
  Tag "div"
    Id "#a"
```

## An implicit div and class

```haml
.a
```

```tree
Document
  Tag "div"
    Class ".a"
```

## Class and id shortcuts

```haml
.a#b
```

```tree
Document
  Tag "div"
    Class ".a"
    Id "#b"
```

## A hash attribute

```haml
%div{ :a => b }
```

```tree
Document
  Tag "div"
    HashAttributes "{ :a => b }"
```

## A nested attribute hash

```haml
%div{ :data => { a => b } }
```

```tree
Document
  Tag "div"
    HashAttributes "{ :data => { a => b } }"
```

## A multiline attribute hash

```haml
%div{ :a => b,
      :c => d}
```

```tree
Document
  Tag "div"
    HashAttributes "{ :a => b,\n      :c => d}"
```

## A boolean HTML attribute

```haml
%div(a)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a)"
      HtmlAttribute "a"
```

## A local variable attribute

```haml
%div(a=b)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a=b)"
      HtmlAttribute "a"
        RubyExpression "b"
```

## A class variable attribute

```haml
%div(a=@@b)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a=@@b)"
      HtmlAttribute "a"
        RubyExpression "@@b"
```

## An instance variable attribute

```haml
%div(a=@b)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a=@b)"
      HtmlAttribute "a"
        RubyExpression "@b"
```

## A global variable attribute

```haml
%div(a=$b)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a=$b)"
      HtmlAttribute "a"
        RubyExpression "$b"
```

## Two HTML attributes

```haml
%div(key1=value1 key2=value2)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(key1=value1 key2=value2)"
      HtmlAttribute "key1"
        RubyExpression "value1"
      HtmlAttribute "key2"
        RubyExpression "value2"
```

## Multiline HTML attributes

```haml
%div(key1=value1
     key2=value2)
```

```tree
Document
  Tag "div"
    HtmlAttributes "(key1=value1\n     key2=value2)"
      HtmlAttribute "key1"
        RubyExpression "value1"
      HtmlAttribute "key2"
        RubyExpression "value2"
```

## A quoted attribute

```haml
%div(a="b")
```

```tree
Document
  Tag "div"
    HtmlAttributes "(a=\"b\")"
      HtmlAttribute "a"
        String "\"b\""
```

## A closing brace inside a quoted attribute

```haml
%div(@a.b="}")
```

```tree
Document
  Tag "div"
    HtmlAttributes "(@a.b=\"}\")"
      HtmlAttribute "@a.b"
        String "\"}\""
```

## An object reference and prefix

```haml
%div[@user, :greeting]
```

```tree
Document
  Tag "div"
    ObjectReference "[@user, :greeting]"
```

## An object reference and a hash

```haml
%div[user]{:class => 'alpha bravo'}
```

```tree
Document
  Tag "div"
    ObjectReference "[user]"
    HashAttributes "{:class => 'alpha bravo'}"
```

## A Ruby expression

```haml
= a
```

```tree
Document
  Output "= a"
```

## A comma continuation

```haml
= a,
    b
```

```tree
Document
  Output "= a, b"
```

## A blank line after a comma

```haml
= a,

  b
```

```tree
Document
  Output "= a, b"
```

## Escaped output

```haml
&= a
```

```tree
Document
  Output "&= a"
```

## Unescaped output

```haml
!= a
```

```tree
Document
  Output "!= a"
```

## Preserved output

```haml
~ a
```

```tree
Document
  Output "~ a"
```

## A silent script

```haml
- a
```

```tree
Document
  Control "- a"
```

## A pipe continuation

```haml
- a |
  b |
```

```tree
Document
  Control "- a b"
```

## Continued Ruby followed by output

```haml
- a + |
  b |
= c
```

```tree
Document
  Control "- a + b"
  Output "= c"
```

## A block parameter

```haml
- a do |b|
```

```tree
Document
  Control "- a do |b|"
```

## Nested siblings in a Ruby block

```haml
- a do |b|
  .row
    .cell
  .row
    .cell
```

```tree
Document
  Control "- a do |b|"
    Tag "div"
      Class ".row"
      Tag "div"
        Class ".cell"
    Tag "div"
      Class ".row"
      Tag "div"
        Class ".cell"
```

## An inline HTML comment

```haml
/ a
```

```tree
Document
  HtmlComment "/ a"
```

## A nested tag

```haml
/
  %div a
```

```tree
Document
  HtmlComment "/"
    Tag "div"
      Text "a"
```

## A conditional comment

```haml
/[if IE]
  %div a
```

```tree
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "a"
```

## An inline Haml comment

```haml
-# a
```

```tree
Document
  HamlComment "-# a"
```

## An indented Haml comment

```haml
-#
  a
    b
```

```tree
Document
  HamlComment "-#\n  a\n    b"
```

## Plain JavaScript

```haml
:javascript
  a
```

```tree
Document
  Filter "javascript"
```

## Multiline interpolation

```haml
:javascript
  #{a(
    b
  )}
```

```tree
Document
  Filter "javascript"
    Interpolation "\#{a(\n    b\n  )}"
```

## Plain text

```haml
a
```

```tree
Document
  Text "a"
```

## An explicit text marker

```haml
== a
```

```tree
Document
  Text "a"
```

## Interpolation followed by text

```haml
#{a} b
```

```tree
Document
  InterpolatedText "\#{a} b"
    Interpolation "\#{a}"
```

## Escaped interpolation

```haml
\#{a}
```

```tree
Document
  InterpolatedText "\#{a}"
    Interpolation "\#{a}"
```

## A local named like an internal variable

```haml no-newline
- _hamli_attribute_0 = 'en'
%a{title: name, lang: _hamli_attribute_0}
= _hamli_attribute_0
```

```json locals
{"name":"x"}
```

```html
<a lang="en" title="x"></a>
en
```

## Nested tags and untrusted output

```haml no-newline
%ul
  - items.each do |item|
    %li.row{title: item}= item
```

```json locals
{"items":["<&"]}
```

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

## Whitespace control across branches

```haml no-newline
- if true
  a
- else
  b
%br>
c
```

```html
a<br>c
```

## Interpolation inside a compact tag

```haml no-newline
%div<
  hello
  #{name}!
  world
```

```json locals
{"name":"Ruby"}
```

```html
<div>hello
Ruby!world</div>
```

## A duplicated attribute name

```haml no-newline
%a{'aria-a': 2, aria: {a: 1}}
```

```html
<a aria-a="1" aria-a="2"></a>
```

## False and nil class and id values

```haml no-newline
%p{class: false, id: nil}
```

```html
<p class="" id=""></p>
```

## False boolean and ordinary attributes

```haml no-newline
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

```html
<div custom="false" nomodule="false"></div>
```

## A dynamic HTML attribute

```haml no-newline
%p(title="Hi #{name}")
```

```json locals
{"name":"<&"}
```

```html
<p title="Hi &lt;&amp;"></p>
```

## Single-quoted attribute values

```haml no-newline
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

```json locals
{"name":"Alice"}
```

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

## Escaped interpolation and literal backslashes

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

```json locals
{"name":"<"}
```

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## A continued attribute string

```haml no-newline
%div{title: "hello
  world #{name}"}
```

```json locals
{"name":"<&"}
```

```html
<div title="hello
world &lt;&amp;"></div>
```

## Overlapping id and data names

```haml no-newline
%p{id: 'k', data: {a: value, a_b: 1}}
```

```json locals
{"value":"x"}
```

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

## Shorthand and computed attributes

```haml no-newline
.box{props}
```

```json locals
{"props":{"class":["box","large"]}}
```

```html
<div class="box large"></div>
```

## An attribute name starting with a hash

```haml no-newline
%p(#foo=name)
```

```json locals
{"name":"<&"}
```

```html
<p #foo="&lt;&amp;"></p>
```

## Rescue and ensure inside an output block

```haml no-newline
= 1.times do
  - raise 'error'
- rescue
  recovered
- ensure
  done
%p after
```

```html
1<p>after</p>
```

## An empty else

```haml no-newline
- if false
  a
- else
b
```

```html
b
```

## Ruby assignments and LF line endings

```haml no-newline
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

```html
42
3
6
```

## Multiline plain text and LF line endings

```haml no-newline
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

```html
a4b

4
```

## Skipped blank lines

```haml no-newline
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

```html
3&#x000A;
<script>
  6
</script>
7
```

## A template literal in a second JavaScript filter

```haml no-newline
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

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

```haml no-newline
%div
  :javascript
    if (ok) {
      run();
    }
```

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

```haml
:javascript
  x = #{[1,
    2].size};
```

```html
<script>
  x = 2;
</script>
```

## Multiline expressions in an escaped filter

```haml no-newline
:escaped
  <#{[1,
    2].join('&')}>
```

```html
&lt;1&amp;2&gt;
```

## Escaped and unescaped occurrences of the same expression

```haml
:plain
  \#{1} #{1}
```

```html
#{1} 1

```

## An empty plain filter before a multiline expression

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

```html

Bar
```

## An empty plain filter between preformatted lines

```haml no-newline
%pre
  Foo
  :plain
  Bar
```

```html
<pre>Foo

Bar</pre>
```

## Line numbers across a Ruby filter

```haml no-newline
:ruby
  line = __LINE__
= line
= __LINE__
```

```html
2
4
```

## An HTML5 doctype

```haml no-newline
!!! 5
```

```html
<!DOCTYPE html>
```

## Multiple lines inside code

```haml no-newline
%code
  a
  b
```

```html
<code>a
b</code>
```

## Quotes in a literal

```haml no-newline
= "'>\""
```

```html
&#39;&gt;&quot;
```

## Interpolated text

```haml no-newline
%p Hello #{name}
```

```json locals
{"name":"<Ruby>"}
```

```html
<p>Hello &lt;Ruby&gt;</p>
```

## A trimmed tag in else and LF line endings

```haml no-newline
- if true
  A
- else
  %b> B
```

```html
A
```

## A conditional inside pre and LF line endings

```haml no-newline
%pre
  A
  - if true
    B
  C
```

```html
<pre>A
BC</pre>
```

## An empty else inside textarea and LF line endings

```haml no-newline
%textarea
  - if true
    B
  - else
    -# empty
  C
```

```html
<textarea>B
C</textarea>
```

## A conditional inside another branch and LF line endings

```haml no-newline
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

```html
<pre>B
C</pre>
```

## A final branch inside a compact tag and LF line endings

```haml no-newline
%span<
  - if false
    A
  - else
    B
  C
```

```html
<span>BC</span>
```

## A loop inside pre and LF line endings

```haml no-newline
%pre
  - 2.times do
    %i B
  C
```

```html
<pre><i>B</i><i>B</i>C</pre>
```

## A skipped loop inside pre and LF line endings

```haml no-newline
%pre
  A
  - 0.times do
    B
  C
```

```html
<pre>A
C</pre>
```

## Pipe-continued hash attributes

```haml no-newline
%input{ |
  type: "checkbox" |
} |
%hr
```

```html
<input type="checkbox">
<hr>
```

## Ruby operators and block parameters in multiline attributes

```haml no-newline
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

```html
<p title="3"></p>
```

## Trailing whitespace in joined inline text

```haml no-newline
%p a |
  b |
```

```html
<p>a b</p>
```

## Literal pipes and block parameters

```haml no-newline
a|
- [1].each do |x |
  = x
```

```html
a|
1
```

## Pipe-terminated Ruby followed by text

```haml no-newline
= 'a' +  |
  'b' + |
  'c' |
'd'
```

```html
abc
'd'
```

## Line numbers after multiline attributes in a branch

```haml no-newline
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

```html
<p a="2" b="4"></p>
4
```
