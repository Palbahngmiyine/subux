open Subux_lib
open Domain

let fail msg =
  prerr_endline ("FAIL: " ^ msg);
  exit 1

let assert_true (cond : bool) (msg : string) : unit =
  if not cond then fail msg

let assert_eq_str (actual : string) (expected : string) (msg : string) : unit =
  if actual <> expected then
    fail
      (Printf.sprintf "%s\n  Expected: %S\n  Actual:   %S" msg expected actual)

let assert_contains (haystack : string) (needle : string) (msg : string) : unit
    =
  let hlen = String.length haystack in
  let nlen = String.length needle in
  let rec loop i =
    if i + nlen > hlen then false
    else if String.sub haystack i nlen = needle then true
    else loop (i + 1)
  in
  if nlen > 0 && not (loop 0) then
    fail
      (Printf.sprintf "%s\n  Missing substring: %S\n  In output:\n%s" msg needle
         haystack)

let assert_not_contains (haystack : string) (needle : string) (msg : string) :
    unit =
  let hlen = String.length haystack in
  let nlen = String.length needle in
  let rec loop i =
    if i + nlen > hlen then false
    else if String.sub haystack i nlen = needle then true
    else loop (i + 1)
  in
  if nlen > 0 && loop 0 then
    fail
      (Printf.sprintf "%s\n  Forbidden substring found: %S\n  In output:\n%s"
         msg needle haystack)

(* ==========================================================================
   1. Frontmatter Security & Parsing Tests
   ========================================================================== *)
let test_frontmatter () =
  (* 1.1 preserves YAML metadata, timestamp dates and Markdown body *)
  begin match
    Frontmatter.parse ~file:"test.md"
      "---\ntitle: 글 제목\ndate: 2026-10-09\nseriesOrder: 2\n---\n\n# Body\n"
  with
  | Error e -> fail ("1.1 unexpected error: " ^ error_to_string e)
  | Ok doc ->
      assert_eq_str
        (Option.value ~default:"" doc.meta.title)
        "글 제목" "1.1 title";
      assert_true (doc.meta.series_order = Some 2) "1.1 seriesOrder";
      assert_true
        (doc.meta.date = Some { year = 2026; month = 10; day = 9 })
        "1.1 date";
      assert_eq_str doc.body "\n# Body\n" "1.1 body"
  end;

  (* 1.2 preserves BOM, CRLF, empty metadata and ordinary Markdown handling *)
  begin match
    Frontmatter.parse ~file:"bom.md"
      "\xEF\xBB\xBF---\r\ntitle: Hello\r\n---\r\nBody"
  with
  | Error e -> fail ("1.2 BOM error: " ^ error_to_string e)
  | Ok doc ->
      assert_eq_str
        (Option.value ~default:"" doc.meta.title)
        "Hello" "1.2 BOM title";
      assert_eq_str doc.body "Body" "1.2 BOM body"
  end;

  begin match Frontmatter.parse ~file:"empty.md" "---\n---\nBody" with
  | Error e -> fail ("1.2 empty fm error: " ^ error_to_string e)
  | Ok doc ->
      assert_true (doc.meta.title = None) "1.2 empty fm title";
      assert_eq_str doc.body "Body" "1.2 empty fm body"
  end;

  begin match Frontmatter.parse ~file:"no-fm.md" "\xEF\xBB\xBF# Body" with
  | Error e -> fail ("1.2 no fm error: " ^ error_to_string e)
  | Ok doc -> assert_eq_str doc.body "# Body" "1.2 no fm body"
  end;

  begin match
    Frontmatter.parse ~file:"yaml-fence.md" "---yaml\ntitle: Hello\n---\n"
  with
  | Error e -> fail ("1.2 ---yaml error: " ^ error_to_string e)
  | Ok doc ->
      assert_eq_str
        (Option.value ~default:"" doc.meta.title)
        "Hello" "1.2 ---yaml title"
  end;

  (* 1.3 retains repair for ambiguous colons without changing quoted values *)
  begin match
    Frontmatter.parse ~file:"colon.md"
      "---\ntitle: Architecture: System overview # note\ndescription: \"Already: quoted\"\nurl: https://example.com\n---\n"
  with
  | Error e -> fail ("1.3 colon repair error: " ^ error_to_string e)
  | Ok doc ->
      assert_eq_str
        (Option.value ~default:"" doc.meta.title)
        "Architecture: System overview" "1.3 colon title";
      assert_eq_str
        (Option.value ~default:"" doc.meta.description)
        "Already: quoted" "1.3 colon description";
      assert_eq_str
        (Option.value ~default:"" (List.assoc_opt "url" doc.meta.extra_fields))
        "https://example.com" "1.3 colon url"
  end;

  (* 1.4 rejects executable frontmatter languages and JavaScript tags *)
  begin match
    Frontmatter.parse ~file:"js.md"
      "---js\n({title: (process.title = \"unsafe\")})\n---\n"
  with
  | Ok _ -> fail "1.4 ---js should be rejected"
  | Error _ -> ()
  end;

  begin match
    Frontmatter.parse ~file:"tag.md"
      "---\ntitle: !!js/function function() {}\n---\n"
  with
  | Ok _ -> fail "1.4 !!js/function should be rejected"
  | Error _ -> ()
  end;

  (* 1.5 rejects aliases, cyclic metadata, invalid YAML and non-mapping metadata *)
  List.iter
    (fun bad_body ->
      match
        Frontmatter.parse ~file:"bad.md" ("---\n" ^ bad_body ^ "\n---\n")
      with
      | Ok _ -> fail ("1.5 expected rejection for: " ^ bad_body)
      | Error _ -> ())
    [
      "base: &base [one, two]\ncopy: *base";
      "cycle: &cycle [*cycle]";
      "title: [unclosed";
      "- item";
      "plain scalar";
    ];

  begin match Frontmatter.parse ~file:"unclosed.md" "---\ntitle: Unclosed" with
  | Ok _ -> fail "1.5 unclosed frontmatter should fail"
  | Error _ -> ()
  end;

  List.iter (fun title ->
    match Frontmatter.parse ("---\ntitle: " ^ title ^ " # comment\n---\nBody") with
    | Error e -> fail ("plain scalar: " ^ error_to_string e)
    | Ok doc -> assert_true (doc.meta.title = Some title) "plain title and comment")
    [ "Rob Pike's 5 Rules of Programming"; "A [plain] title" ];
  begin match Frontmatter.parse
      "---\ntags: [one, \"two # literal\", 'three # literal'] # comment\n---\n" with
  | Error e -> fail ("quoted inline list: " ^ error_to_string e)
  | Ok doc -> assert_true (doc.meta.tags = ["one"; "two # literal"; "three # literal"])
      "quoted list values retain hash after whitespace"
  end;
  List.iter (fun value ->
    match Frontmatter.parse ("---\ntitle: " ^ value ^ "\n---\n") with
    | Ok _ -> fail "malformed or unsafe title accepted"
    | Error _ -> ()) [ "'unclosed"; "\"unclosed"; "[one, two"; "Name &anchor" ];
  List.iter (fun nested ->
    match Frontmatter.parse ("---\n" ^ nested ^ "\n---\n") with
    | Ok _ -> fail ("malformed nested YAML accepted: " ^ nested)
    | Error _ -> ())
    [
      "hero:\n  name: \"Landing";
      "hero:\n  tagline: 'Unclosed";
      "features:\n  - title: \"Unfinished\n    details: ok";
      "tags:\n  - \"unfinished";
      "tags:\n  - [unclosed";
    ];
  print_endline "PASS: Frontmatter security and parsing tests"

(* ==========================================================================
   2. Markdown Rendering Tests
   ========================================================================== *)
let render_html (md : string) : string = (Markdown.render md).html

let test_markdown_rendering () =
  (* 2.1 wiki links retain aliases, nested paths and fragment targets *)
  let html_wiki =
    render_html
      "[[System Architecture|별칭]] [[2026/Guide#section]] [[already%20encoded]]"
  in
  assert_contains html_wiki
    "class=\"internal new\" href=\"/system-architecture\">별칭</a>" "2.1 wiki alias";
  assert_contains html_wiki "href=\"/2026/guide#section\"" "2.1 wiki nested fragment";
  assert_contains html_wiki "href=\"/already%20encoded\""
    "2.1 wiki already encoded";

  (* 2.2 wiki links cannot become external hosts through slash or control prefixes *)
  List.iter
    (fun target ->
      let h = render_html ("[[" ^ target ^ "]]") in
      assert_contains h "href=\"/evil.com" ("2.2 wiki safe host: " ^ target);
      assert_not_contains h "href=\"//evil.com"
        ("2.2 wiki no protocol-relative host: " ^ target))
    [ "//evil.com"; "\\evil.com"; "\t//evil.com"; "//evil.com/path" ];
  assert_contains
    (render_html "[External](https://example.com)")
    "href=\"https://example.com\"" "2.2 external normal link";

  (* 2.3 callouts retain titles, first-paragraph formatting, links and following paragraphs *)
  let html_callout =
    render_html
      "> [!warning]+ **주의**\n> **본문**과 [링크](/post)입니다.\n>\n> 두 번째 문단"
  in
  assert_contains html_callout
    "class=\"callout-warning\" data-callout=\"warning\" data-expandable=\"true\" data-expanded=\"true\""
    "2.3 callout attributes";
  assert_contains html_callout
    "class=\"callout-title-text\"><strong>주의</strong>" "2.3 callout title";
  assert_contains html_callout "class=\"callout-content\">"
    "2.3 callout content wrapper";
  assert_contains html_callout
    "<strong>본문</strong>과 <a href=\"/post\">링크</a>입니다."
    "2.3 callout first paragraph body";
  assert_contains html_callout "<p>두 번째 문단</p>"
    "2.3 callout second paragraph";

  (* 2.4 callouts support defaults and nested content without admitting raw HTML *)
  let html_nested =
    render_html
      "> [!unknown]- 제목 <img src=x onerror=alert(1)>\n> Body\n>\n> > [!tip] 내부\n> > [unsafe](javascript:alert%281%29)"
  in
  assert_contains html_nested
    "class=\"callout-note\" data-callout=\"note\" data-expandable=\"true\" data-expanded=\"false\""
    "2.4 unknown callout defaults to note";
  assert_contains html_nested "class=\"callout-tip\"" "2.4 nested tip callout";
  assert_contains html_nested "<p>Body</p>" "2.4 outer body";
  assert_contains html_nested "<a>unsafe</a>" "2.4 disarmed unsafe link";
  assert_not_contains html_nested "<img" "2.4 no raw HTML img";
  assert_not_contains html_nested "javascript:" "2.4 no javascript scheme";

  (* 2.5 GFM tables, task lists and strikethrough render as semantic HTML *)
  let html_gfm =
    render_html
      "| Name | Count |\n| :--- | ---: |\n| Pod | 2 |\n\n- [x] Done\n\n~~Removed~~"
  in
  assert_contains html_gfm "<table>" "2.5 table";
  assert_contains html_gfm "<th align=\"left\">Name</th>" "2.5 th align left";
  assert_contains html_gfm "<td align=\"right\">2</td>" "2.5 td align right";
  assert_contains html_gfm "<input type=\"checkbox\" checked disabled>"
    "2.5 task list checkbox";
  assert_contains html_gfm "<del>Removed</del>" "2.5 strikethrough";
  let table_pipes = render_html
      "| Expression |\n| --- |\n| **`a \\|\\| <b>`** |\n\nOutside: `a \\| b`" in
  assert_contains table_pipes "<strong><code>a || &lt;b&gt;</code></strong>"
    "2.5 table code unescapes delimiter pipes and preserves escaping";
  assert_contains table_pipes "<code>a \\| b</code>"
    "2.5 code outside tables keeps literal backslashes";

  (* 2.6 syntax highlighting preserves aliases and leaves text and Mermaid fences untouched *)
  let padded_table = render_html
      "| Code |\n| --- |\n| `  foo  ` |\n| `  a \\| b  ` |\n| `   ` |\n| `` `foo` `` |\n" in
  assert_contains padded_table "<code> foo </code>"
    "table code normalizes surrounding spaces only once";
  assert_contains padded_table "<code> a | b </code>"
    "table pipe unescaping preserves significant surrounding spaces";
  assert_contains padded_table "<code>   </code>" "all-space table code stays intact";
  assert_contains padded_table "<code>`foo`</code>" "table code retains literal backticks";

  let html_code =
    render_html
      "```sh\necho \"hello\"\n```\n\n```yml\nname: test\n```\n\n```json\n{\"ready\":true}\n```\n\n```text\nplain <text>\n```\n\n```mermaid\ngraph LR; A --> B\n```"
  in
  assert_contains html_code "class=\"hljs language-sh\"" "2.6 sh class";
  assert_contains html_code "class=\"hljs-string\">\"hello\"</span>"
    "2.6 sh string";
  assert_contains html_code "class=\"hljs language-yml\"" "2.6 yml class";
  assert_contains html_code "class=\"hljs-attr\">name:</span>" "2.6 yml attr";
  assert_contains html_code "class=\"hljs language-json\"" "2.6 json class";
  assert_contains html_code "<code class=\"language-text\">plain &#x3C;text>"
    "2.6 text fence untouched";
  assert_contains html_code "<code class=\"language-mermaid\">graph LR; A --> B"
    "2.6 mermaid fence untouched";
  assert_contains html_code "class=\"sx-code-block\"" "2.6 themeable code wrapper";
  assert_contains html_code "class=\"sx-code-copy\" aria-label=\"Copy code\""
    "2.6 accessible copy control";
  let hostile_fence = render_html "```x\"<img\n<script>alert(1)</script>\n```" in
  assert_not_contains hostile_fence "<img" "2.6 language label escaped";
  assert_not_contains hostile_fence "<script>" "2.6 code text escaped";

  (* 2.6.1 a shell reads URLs, paths, numbers and dotted names as words, and
     opens a comment with "#" only where a word starts *)
  let code lang lines =
    render_html ("```" ^ lang ^ "\n" ^ String.concat "\n" lines ^ "\n```")
  in
  let token cls text = "<span class=\"hljs-" ^ cls ^ "\">" ^ text ^ "</span>" in
  let shell_code =
    code "bash"
      [ "curl http://10.0.0.1:80/a//b # note"; "echo $# x#y"; "cd /usr/local/bin";
        "ls /export ../local ./done"; "ping api.local"; "if true; then exit 1; fi" ]
  in
  List.iter
    (fun (expected, message) ->
      assert_contains shell_code (expected ^ "\n") ("2.6.1 " ^ message))
    [
      ("curl http://10.0.0.1:80/a//b " ^ token "comment" "# note", "shell URL and port stay plain");
      (token "built_in" "echo" ^ " $# x#y", "shell # inside a word is not a comment");
      (token "built_in" "cd" ^ " /usr/local/bin", "shell path holds no keyword");
      ("ls /export ../local ./done", "shell path that starts with a keyword name");
      ("ping api.local", "shell host name holds no keyword");
      ( token "keyword" "if" ^ " " ^ token "literal" "true" ^ "; " ^ token "keyword" "then" ^ " "
        ^ token "built_in" "exit" ^ " 1; " ^ token "keyword" "fi",
        "shell keywords, literals and builtins" );
    ];
  assert_contains (code "python" [ "q = a // b  # floor" ])
    ("q = a // b  " ^ token "comment" "# floor" ^ "\n")
    "2.6.1 Python floor division is not a comment";
  assert_contains (code "js" [ "x // note" ]) ("x " ^ token "comment" "// note" ^ "\n")
    "2.6.1 line comment kept";
  assert_contains (code "nginx" [ "proxy_pass http://backend;" ]) "proxy_pass http://backend;\n"
    "2.6.1 URL outside a string is not a comment";

  (* 2.6.2 YAML tokens: document marker, comment, bullet, key, literal, number, scalar *)
  let yaml_code =
    code "yaml"
      [ "---"; "# note"; "ports:"; "  - name: http"; "    port: 80"; "clusterIP: 10.96.30.100";
        "image: nginx:1.27"; "ready: true # yes"; "no-cache: \"a # b\""; "tags: [a, 2, false]";
        "- Ingress"; "\"a key\": v"; "- http://example.com"; "이름: 값" ]
  in
  let attr = token "attr" and str = token "string" and num = token "number" in
  let bullet = token "bullet" "-" in
  List.iter
    (fun (expected, message) ->
      assert_contains yaml_code (expected ^ "\n") ("2.6.2 " ^ message))
    [
      (token "meta" "---", "document marker");
      (token "comment" "# note", "comment");
      (attr "ports:", "key without a value");
      ("  " ^ bullet ^ " " ^ attr "name:" ^ " " ^ str "http", "key in a list item");
      ("    " ^ attr "port:" ^ " " ^ num "80", "number");
      (attr "clusterIP:" ^ " " ^ num "10.96" ^ num ".30" ^ num ".100", "dotted address");
      (attr "image:" ^ " " ^ str "nginx:1.27", "colon inside a scalar");
      (attr "ready:" ^ " " ^ token "literal" "true" ^ " " ^ token "comment" "# yes",
       "literal and trailing comment");
      (attr "no-cache:" ^ " " ^ str "\"a # b\"", "key that starts with a literal word, # in quotes");
      (attr "tags:" ^ " [" ^ str "a" ^ ", " ^ num "2" ^ ", " ^ token "literal" "false" ^ "]",
       "flow sequence");
      (bullet ^ " " ^ str "Ingress", "scalar in a list");
      (attr "\"a key\":" ^ " " ^ str "v", "quoted key");
      (bullet ^ " " ^ str "http://example.com", "URL in a list is not a key");
      (attr "이름:" ^ " " ^ str "값", "non-ASCII key");
    ];

  (* 2.6.3 JSON punctuation is a token, literals take the keyword color, and a
     number keeps its sign *)
  let punct = token "punctuation" in
  assert_contains (code "json" [ "{\"ok\": [false], \"n\": -1}" ])
    (punct "{" ^ attr "\"ok\"" ^ punct ":" ^ " " ^ punct "["
     ^ token "literal" (token "keyword" "false") ^ punct "]" ^ punct "," ^ " " ^ attr "\"n\""
     ^ punct ":" ^ " " ^ num "-1" ^ punct "}" ^ "\n")
    "2.6.3 JSON punctuation, literal and negative number";
  assert_not_contains (code "js" [ "f({a: [1]})" ]) "hljs-punctuation"
    "2.6.3 punctuation tokens are JSON only";

  (* 2.6.4 tokens only wrap code text: without the token tags every line is
     its escaped source, whatever it holds *)
  let escaped text =
    String.concat "&#x3C;"
      (String.split_on_char '<' (String.concat "&amp;" (String.split_on_char '&' text)))
  in
  let strip_tokens html =
    let len = String.length html in
    let buf = Buffer.create len in
    let at i prefix =
      i + String.length prefix <= len && String.sub html i (String.length prefix) = prefix
    in
    let rec loop i =
      if i < len then
        if at i "</span>" then loop (i + 7)
        else if at i "<span class=\"hljs-" then loop (String.index_from html i '>' + 1)
        else begin Buffer.add_char buf html.[i]; loop (i + 1) end
    in
    loop 0;
    Buffer.contents buf
  in
  let code_text lang html =
    let open_tag = "<code class=\"hljs language-" ^ lang ^ "\">" in
    let rec find i =
      if i + String.length open_tag > String.length html then fail ("2.6.4 no " ^ lang ^ " code block")
      else if String.sub html i (String.length open_tag) = open_tag then i + String.length open_tag
      else find (i + 1)
    in
    let start = find 0 in
    let rec close i =
      if String.sub html i 13 = "</code></pre>" then i else close (i + 1)
    in
    String.sub html start (close start - start)
  in
  let odd_lines =
    [ "<script>alert(1)</script>&amp;"; "k: <b>&"; "<b>: v"; "- <b>"; "\"<b>\": '<b>'"; "# <b> &";
      "[<b>, {a: <b>}]"; "x // <b>"; "echo \"<b>\" # <b>"; "{\"<b>\": [true, -1, <b>]}";
      "true<b>"; "1<b>"; " "; "\t"; "-"; "- "; "--"; "---"; "--- "; "---x"; "\""; "'"; "\"\\";
      "'a''"; "0x"; "1e"; "1e+"; "-."; "."; ":"; "a:"; ": a"; "]"; "}"; "[[{"; "한글: <값>" ]
  in
  List.iter
    (fun lang ->
      assert_eq_str
        (strip_tokens (code_text lang (code lang odd_lines)))
        (String.concat "" (List.map (fun line -> escaped line ^ "\n") odd_lines))
        ("2.6.4 " ^ lang ^ " code text escaped once inside and outside tokens"))
    [ "yaml"; "bash"; "json"; "js"; "python" ];

  (* 2.6.5 a long line of plain words is scanned for a key once, not per word *)
  let words = String.concat " " (List.init 40000 (fun _ -> "word")) in
  let started = Sys.time () in
  let long_yaml = code "yaml" [ "description: " ^ words ] in
  assert_contains long_yaml (attr "description:" ^ " " ^ str "word" ^ " " ^ str "word")
    "2.6.5 long YAML line tokens";
  assert_true (Sys.time () -. started < 2.0) "2.6.5 long YAML line renders in linear time";

  (* 2.7 footnotes retain target links and plain-text hover content inside callouts *)
  let html_fn =
    render_html
      "> [!note] 각주\n> 문장[^1]\n\n[^1]: **설명**과 [링크](/post)."
  in
  assert_contains html_fn "data-footnote-content=\"설명과 링크.\""
    "2.7 footnote tooltip";
  assert_contains html_fn "href=\"#user-content-fn-1\"" "2.7 footnote href";
  assert_contains html_fn "id=\"user-content-fn-1\"" "2.7 footnote target id";
  assert_contains html_fn "href=\"#user-content-fnref-1\""
    "2.7 footnote backref";
  assert_contains html_fn "class=\"sr-only\">각주</h2>"
    "2.7 accessible footnote heading";
  assert_contains html_fn "aria-describedby=\"footnote-label\""
    "2.7 reference described by footnote heading";
  assert_contains html_fn "↩</a></p>" "2.7 backlink stays in the note paragraph";

  let titled = Markdown.render ~heading_base:2 ~page_title:"Page title"
      "\n# **Page title**\n\n## Section\n\nBody" in
  assert_not_contains titled.html "Page title" "template owns a matching leading title";
  assert_true (titled.page_title_id = Some "page-title") "removed H1 keeps its generated anchor";
  assert_contains titled.html "<h2 id=\"section\">" "body headings retain their hierarchy";
  assert_contains titled.html "Body" "removing a duplicate title preserves body text";
  assert_not_contains (Markdown.render ~page_title:"Page title" "Page title\n==========\n").html
    "<h1" "Setext duplicate titles are removed";
  assert_contains (Markdown.render ~heading_base:2 ~page_title:"Other" "# Page title").html
    "Page title" "a different body heading is preserved";
  assert_contains (Markdown.render ~page_title:"Page title" "Intro\n\n# Page title").html
    "<h1" "later matching headings are not removed";
  assert_true ((Markdown.render ~page_title:"Page title" "Page title\n==========\n").page_title_id
      = Some "page-title") "Setext title keeps its generated anchor";
  assert_true ((Markdown.render ~page_title:"main-content" "# main-content").page_title_id
      = Some "main-content-1") "title anchors avoid reserved template IDs";
  List.iter (fun control_id ->
    let headings = Markdown.render ("## " ^ control_id ^ "\n\n## " ^ control_id) in
    assert_contains headings.html ("id=\"" ^ control_id ^ "-1\"")
      "body headings avoid navigation and outline control IDs";
    assert_contains headings.html ("id=\"" ^ control_id ^ "-2\"")
      "repeated control-like headings keep unique anchors";
    assert_not_contains headings.html ("id=\"" ^ control_id ^ "\"")
      "body headings never claim a template control ID";
    let titled = Markdown.render ~page_title:control_id
        ("# " ^ control_id ^ "\n\n## " ^ control_id) in
    assert_true (titled.page_title_id = Some (control_id ^ "-1"))
      "removed titles also avoid control IDs";
    assert_contains titled.html ("id=\"" ^ control_id ^ "-2\"")
      "body headings do not reuse the removed title anchor")
    ["jt-main-nav"; "jt-menu-toggle"; "jt-sidebar"; "jt-sidebar-toggle";
     "jt-sidebar-backdrop"; "jt-outline"; "jt-outline-toggle"];
  assert_true ((Markdown.render ~page_title:"Other" "# Page title").page_title_id = None)
    "nonmatching titles do not allocate a template anchor";
  assert_true ((Markdown.render ~page_title:"Page title" "Intro\n\n# Page title").page_title_id = None)
    "later headings do not allocate a template anchor";

  let repeated_fn =
    render_html "First[^note] then[^note] and last[^note].\n\n[^note]: [Unsafe](javascript:alert(1))."
  in
  List.iter
    (fun suffix ->
      assert_contains repeated_fn ("id=\"user-content-fnref-note" ^ suffix ^ "\"")
        "2.7 repeated reference has a unique target";
      assert_contains repeated_fn ("href=\"#user-content-fnref-note" ^ suffix ^ "\"")
        "2.7 every reference has a backlink")
    [ ""; "-2"; "-3" ];
  assert_contains repeated_fn "aria-label=\"Back to reference 1-2\">↩<sup>2</sup></a>"
    "2.7 repeated backlink identifies its reference";
  assert_contains repeated_fn "↩<sup>3</sup></a></p>"
    "2.7 all backlinks stay in the final paragraph";
  assert_not_contains repeated_fn "#user-content-fnref-note-4"
    "2.7 no backlink to a nonexistent reference";
  assert_not_contains repeated_fn "javascript:" "2.7 repeated note keeps URL sanitization";

  print_endline
    "PASS: Markdown rendering tests"

(* ==========================================================================
   3. Safe URLs & Video Directive Tests
   ========================================================================== *)
let test_safe_urls () =
  (* 3.1 removes executable and data URLs including browser-normalized obfuscations *)
  List.iter
    (fun url ->
      let html = render_html ("[link](" ^ url ^ ")\n\n![image](" ^ url ^ ")") in
      assert_eq_str html "<p><a>link</a></p>\n<p><img loading=\"lazy\" decoding=\"async\" alt=\"image\"></p>"
        ("3.1 unsafe url disarmed: " ^ url))
    [
      "javascript:alert%281%29";
      "JAVASCRIPT:alert%281%29";
      "data:text/html,unsafe";
      "vbscript:msgbox%281%29";
      "file:///etc/passwd";
    ];

  (* 3.2 Markdown-encoded control characters remain inert relative paths *)
  let html_ctrl = render_html "[link](java&#x09;script:alert%281%29)" in
  assert_eq_str html_ctrl "<p><a href=\"java%09script:alert%281%29\">link</a></p>"
    "3.2 encoded tab in link destination";

  (* 3.3 preserves relative, fragment, network, HTTP and contact links *)
  List.iter
    (fun url ->
      let html = render_html ("[link](" ^ url ^ ")") in
      assert_eq_str html
        ("<p><a href=\"" ^ url ^ "\">link</a></p>")
        ("3.3 safe url preserved: " ^ url))
    [
      "/2026/getting-started";
      "../post";
      "#user-content-fn-1";
      "//example.com/page";
      "https://example.com/page";
      "http://example.com/page";
      "mailto:reader@example.com";
      "tel:+821012345678";
    ];

  (* 3.4 preserves existing MP4 videos and rejects unsafe video sources *)
  let safe_video =
    render_html
      "::video{src=\"https://cdn.example.com/demo.mp4\" title=\"시연 영상\"}"
  in
  assert_contains safe_video "src=\"https://cdn.example.com/demo.mp4\""
    "3.4 video src";
  List.iter
    (fun attr -> assert_contains safe_video attr ("3.4 video attr " ^ attr))
    [ "controls"; "muted"; "playsinline"; "preload=\"metadata\""; "class=\"article-video\""; "aria-label=\"시연 영상\"" ];

  List.iter
    (fun bad_url ->
      let unsafe_video =
        render_html ("::video{src=\"" ^ bad_url ^ "\"}")
      in
      assert_not_contains unsafe_video " src="
        ("3.4 unsafe video src rejected: " ^ bad_url))
    [
      "javascript:alert(1)";
      "java&#x09;script:alert(1)";
      "java\tscript:alert(1)";
      "java&#x0a;script:alert(1)";
      "  JAVASCRIPT:alert(1)";
      "data:text/html,unsafe";
      "mailto:x@y.z";
    ];

  (* 3.5 preserves footnote targets, tooltips and Markdown formatting *)
  let html_fn =
    render_html "**Text**[^1]\n\n[^1]: Note with [link](/post)."
  in
  assert_contains html_fn "<strong>Text</strong>" "3.5 strong text";
  assert_contains html_fn "data-footnote-content=\"Note with link."
    "3.5 footnote tooltip";
  assert_contains html_fn "href=\"#user-content-fn-1\"" "3.5 fn href";
  assert_contains html_fn "id=\"user-content-fn-1\"" "3.5 fn id";
  assert_contains html_fn "href=\"/post\"" "3.5 fn inner link";

  print_endline "PASS: Safe URLs & Video directive tests"

(* ==========================================================================
   4. W3C DTCG Design Token & End-to-End Site Builder Tests
   ========================================================================== *)
let test_color_tokens_and_site_builder () =
  let tokens_json =
    In_channel.with_open_bin "../design/tokens.json" In_channel.input_all
  in
  begin match
    Token_compiler.compile_full_stylesheet ~area_tone:Primary_tone tokens_json
  with
  | Error e -> fail ("4.1 token compiler error: " ^ error_to_string e)
  | Ok css ->
      assert_contains css "--sx-color-primary: #c2e7ff;" "4.1 primary token";
      assert_contains css "--sx-color-on-primary: #1f1f1f;"
        "4.1 on-primary token";
      assert_contains css "--sx-color-accent: #ffdac2;" "4.1 accent token";
      assert_contains css "--sx-color-on-accent: #1f1f1f;" "4.1 on-accent token";
      assert_contains css "--sx-color-callout-note: #3b82f6;"
        "4.1 callout-note token";
      assert_contains css "--sx-color-code-string: #0a7f5a;"
        "4.1 code-string token";
      assert_contains css "@media (prefers-color-scheme: dark)"
        "4.1 dark media query";
      assert_contains css ":root[data-theme=\"dark\"]"
        "4.1 explicit dark theme selector";
      assert_not_contains css "--sx-palette-"
        "4.1 palette reference tokens must not be exported"
  end;

  (* 4.2 Test Blog_mode site compilation *)
  let blog_sources : Site_builder.source_file list =
    [
      {
        collection = "articles";
        rel_path = "articles/2026/FUNCTIONAL-ARCHITECTURE.md";
        raw_markdown =
          "---\ntitle: 순수 함수형 아키텍처\ndate: 2026-02-15\n---\n\n본문 [[2026/SYSTEM-DESIGN-PART-1|시스템 설계 1편]]\n";
      };
      {
        collection = "tech";
        rel_path = "tech/2026/SYSTEM-DESIGN-PART-1.md";
        raw_markdown =
          "---\ntitle: 시스템 설계 (1)\ndate: 2026-03-01\nseries: 시스템 설계 시리즈\nseriesOrder: 1\n---\n\n```mermaid\ngraph LR; A --> B\n```\n";
      };
      {
        collection = "tech";
        rel_path = "tech/2026/SYSTEM-DESIGN-PART-2.md";
        raw_markdown =
          "---\ntitle: 시스템 설계 (2)\ndate: 2026-03-10\nseries: 시스템 설계 시리즈\nseriesOrder: 2\n---\n\n2편 본문\n";
      };
      {
        collection = "translations";
        rel_path = "translations/type-driven-design.md";
        raw_markdown =
          "---\ntitle: Type-Driven Design Principles\ndate: 2026-02-10\n---\n\n번역 본문\n";
      };
    ]
  in
  begin match
    Site_builder.compile_site ~config:default_blog_config ~tokens_json
      blog_sources
  with
  | Error e -> fail ("4.2 blog compile error: " ^ error_to_string e)
  | Ok plan ->
      let find_art path =
        List.find_opt
          (fun (a : Site_builder.output_artifact) -> a.out_path = path)
          plan.artifacts
      in
      let index_art = Option.get (find_art "index.html") in
      assert_contains index_art.content "생각" "4.2 blog tab 생각";
      assert_contains index_art.content "기술" "4.2 blog tab 기술";
      assert_contains index_art.content "한국어 번역" "4.2 blog tab 한국어 번역";
      assert_contains index_art.content "번역본에 대한 모든 권리는 원문 저자에게 있습니다."
        "4.2 translations disclaimer";
      assert_contains index_art.content "2026년" "4.2 year header";
      assert_contains index_art.content "2월 15일" "4.2 short korean date";

      let part1_art =
        Option.get
          (find_art "2026/SYSTEM-DESIGN-PART-1/index.html")
      in
      assert_contains part1_art.content "시리즈 · 시스템 설계 시리즈"
        "4.2 series nav label";
      assert_contains part1_art.content "class=\"series-nav-current\""
        "4.2 series current item";
      assert_contains part1_art.content "class=\"series-nav-link\""
        "4.2 series link item";
      assert_contains part1_art.content "mermaid.esm.min.mjs"
        "4.2 mermaid lazy script injected when mermaid block present";

      let not_found_art = Option.get (find_art "404.html") in
      assert_contains not_found_art.content "이곳엔 아무것도 없습니다."
        "4.2 404 page title"
  end;

  (* 4.3 Test Docs_mode site compilation *)
  let docs_sources : Site_builder.source_file list =
    [
      {
        collection = "";
        rel_path = "index.md";
        raw_markdown =
          "---\nlayout: home\nhero:\n  name: \"Subux Docs\"\n  text: \"기술 문서 가이드\"\n  tagline: \"체계적인 기술 문서와 레퍼런스를 작성합니다\"\n  actions:\n    - theme: brand\n      text: 시작하기\n      link: /contents/getting-started\nfeatures:\n  - title: 순수 함수형 파이프라인\n    details: 예측 가능한 정적 빌드와 타입 안전성을 제공합니다.\n  - title: 간결한 정리\n    details: 핵심만 빠르게 파악할 수 있도록 정리합니다.\n---\n";
      };
      {
        collection = "";
        rel_path = "contents/getting-started.md";
        raw_markdown =
          "---\ntitle: 시작하기 가이드\norder: 1\n---\n\n# 시작하기 가이드\n\n## 핵심 원칙\n\n내용\n";
      };
      {
        collection = "";
        rel_path = "contents/configuration.md";
        raw_markdown =
          "---\ntitle: 설정 레퍼런스\norder: 2\n---\n\n# 설정 레퍼런스\n\n## 개요\n\n내용\n";
      };
    ]
  in
  begin match
    Site_builder.compile_site ~config:default_docs_config ~tokens_json
      docs_sources
  with
  | Error e -> fail ("4.3 docs compile error: " ^ error_to_string e)
  | Ok plan ->
      let find_art path =
        List.find_opt
          (fun (a : Site_builder.output_artifact) -> a.out_path = path)
          plan.artifacts
      in
      let home_art = Option.get (find_art "index.html") in
      assert_contains home_art.content "class=\"jt-hero\"" "4.3 hero section";
      assert_contains home_art.content "기술 문서 가이드" "4.3 hero text";
      assert_contains home_art.content "class=\"jt-btn jt-btn-brand\""
        "4.3 hero brand action";
      assert_contains home_art.content "class=\"jt-feature-card\""
        "4.3 feature card";

      let doc1_art =
        Option.get (find_art "contents/getting-started/index.html")
      in
      assert_contains doc1_art.content "class=\"jt-sidebar-link active\""
        "4.3 active sidebar item";
      assert_contains doc1_art.content "On this page" "4.3 right outline TOC";
      List.iter (fun selector -> assert_contains doc1_art.content selector
          "default critical CSS retains built-in menu states")
        [".jt-nav-links[data-open="; ".jt-sidebar[data-ready="; ".jt-outline[data-open="];
      assert_contains doc1_art.content "href=\"#핵심-원칙\""
        "4.3 TOC heading anchor";
      assert_contains doc1_art.content "Next page" "4.3 auto next page pager"
  end;

  (* A site override must be emitted as a separate stylesheet after the theme,
     for every mode; CSS content must never be interpolated into HTML. *)
  List.iter (fun mode ->
    let css = "/* </style><script> */ .jt-hero { max-width: 60rem; }" in
    let config = { default_docs_config with mode; custom_css = Some css; custom_js = Some "/* </script> */" } in
    match Site_builder.compile_site ~config ~tokens_json [] with
    | Error e -> fail ("custom stylesheet: " ^ error_to_string e)
    | Ok plan ->
        let custom = List.find_opt (fun (a : Site_builder.output_artifact) ->
          a.out_path = "assets/custom.css") plan.artifacts in
        assert_true (Option.map (fun (a : Site_builder.output_artifact) -> a.content) custom = Some css)
          "custom CSS emitted unchanged";
        assert_true (List.exists (fun (a : Site_builder.output_artifact) ->
          a.out_path = "assets/custom.js" && a.content = "/* </script> */") plan.artifacts)
          "custom module emitted unchanged";
        List.iter (fun (a : Site_builder.output_artifact) ->
          if Filename.check_suffix a.out_path ".html" then begin
            assert_contains a.content "/assets/custom.css" "custom CSS linked";
            assert_contains a.content "src=\"/assets/custom.js\"" "custom module linked";
            assert_not_contains a.content "/* </script> */" "custom module outside HTML";
            assert_not_contains a.content "<script> */" "custom CSS outside HTML";
            assert_contains a.content ".hljs-keyword" "custom scripts retain dynamic syntax styles";
            assert_contains a.content "--sx-color-callout-todo:" "custom CSS retains public tokens";
            assert_contains a.content ".jt-nav-links[data-open=" "custom scripts retain menu state styles"
          end) plan.artifacts)
    [ Blog_mode; Docs_mode; Unified_mode ];
  print_endline
    "PASS: Design tokens & Site_builder (Blog_mode + Docs_mode) tests"

let test_adapters () =
  let artifact out_path content : Site_builder.output_artifact =
    { out_path; content }
  in
  let public = [ artifact "index.html" "home"; artifact "404.html" "missing";
                 artifact "contents/한글/index.html" "guide";
                 artifact "assets/theme.css" "css" ] in
  let adapt ?(name = "my-subux") ?(date = "2026-10-29") artifacts =
    Adapter.adapt Adapter.Cloudflare ~name ~compatibility_date:date artifacts
  in
  let expect_error result message = match result with
    | Error (Config_error _) -> ()
    | Error e -> fail (message ^ ": " ^ error_to_string e)
    | Ok _ -> fail message
  in
  assert_true (Adapter.of_string "cloudflare" = Ok Adapter.Cloudflare)
    "5.1 Cloudflare adapter selection";
  assert_true (Adapter.of_string "static" = Ok Adapter.Static)
    "5.1 static adapter selection";
  expect_error (Adapter.of_string "cloudflrae") "5.1 reject unsupported adapter";
  assert_true
    (Adapter.adapt Adapter.Static ~name:"" ~compatibility_date:"" public = Ok public)
    "5.2 default static output unchanged";
  begin match adapt public with
  | Error e -> fail (error_to_string e)
  | Ok artifacts ->
      let prefix = Adapter.cloudflare_output_dir ^ "/" in
      let find path =
        match List.find_opt (fun (a : Site_builder.output_artifact) ->
          a.out_path = prefix ^ path) artifacts with
        | Some a -> a.content
        | None -> fail ("5.3 missing artifact: " ^ path)
      in
      let open Json_parser in
      assert_true (parse (find "config.json") =
        Ok (Object [ "buildContext", Object [ "isPreview", Bool false ] ]))
        "5.3 Cloudflare Build Output root schema";
      assert_true (parse (find "workers/default/worker.config.json") =
        Ok (Object [
          "name", String "my-subux";
          "compatibilityDate", String "2026-10-29";
          "workersDev", Bool true;
          "assets", Object [
            "htmlHandling", String "drop-trailing-slash";
            "notFoundHandling", String "404-page";
          ];
        ])) "5.3 assets-only Worker config preserves URLs and 404 status";
      assert_true (List.length artifacts = List.length public + 2)
        "5.3 only supplied assets and deployment configs are packaged";
      List.iter (fun (a : Site_builder.output_artifact) ->
        assert_eq_str (find ("workers/default/assets/" ^ a.out_path)) a.content
          "5.3 preserve public artifact bytes") public;
      assert_true (adapt public = Ok artifacts) "5.3 deterministic packaging"
  end;
  List.iter (fun name ->
    expect_error (adapt ~name public) "5.4 reject invalid Worker name")
    [ ""; "123"; "Uppercase"; "-site"; "site-"; "../site";
      "site\"\nworkersDev=false"; String.make 64 'a' ];
  List.iter (fun date ->
    expect_error (adapt ~date public) "5.5 reject invalid date")
    [ ""; "2026-2-01"; "2026-02-29"; "2026-04-31";
      "2026-13-01"; "2026-10-29T00:00:00"; "2026-10-29\n" ];
  assert_true (Result.is_ok (adapt ~date:"2028-02-29" public))
    "5.5 leap date accepted";
  List.iter (fun path ->
    expect_error (adapt (artifact path "private" :: public))
      "5.6 reject path traversal and unsafe paths")
    [ ""; "/private"; "../private"; "a/../private"; "./private";
      "a//b"; "a/"; "a\\b"; "a\000b"; "a\nb" ];
  expect_error (adapt (artifact "index.html" "duplicate" :: public))
    "5.7 reject duplicate artifacts";
  expect_error (adapt (artifact "assets" "file" :: public))
    "5.7 reject file/directory conflicts";
  expect_error (adapt []) "5.8 require home and 404 artifacts";
  print_endline "PASS: Static and Cloudflare adapter tests"
let test_head_links () =
  let link ?link_type ?sizes rel href = make_head_link ~rel ~href ~link_type ~sizes in
  let ok ?link_type ?sizes rel href = match link ?link_type ?sizes rel href with
    | Ok l -> l
    | Error e -> fail ("8.1 accept " ^ rel ^ " " ^ href ^ ": " ^ error_to_string e)
  in
  List.iter (fun rel -> ignore (ok rel "/favicons/icon.png"))
    [ "icon"; "apple-touch-icon"; "apple-touch-icon-precomposed"; "manifest" ];
  List.iter (fun href -> ignore (ok "icon" href))
    [ "/a.png"; "a.png"; "https://cdn.example.com/a.png"; "//cdn.example.com/a.png" ];
  let expect_error result message = match result with
    | Error (Config_error reason) -> assert_contains reason "headLinks" (message ^ " names the field")
    | Error e -> fail (message ^ ": " ^ error_to_string e)
    | Ok _ -> fail message
  in
  List.iter (fun rel -> expect_error (link rel "/a.png") ("8.2 reject rel " ^ String.escaped rel))
    [ ""; "stylesheet"; "preload"; "modulepreload"; "Icon"; "icon "; "icon stylesheet" ];
  List.iter (fun href -> expect_error (link "icon" href) ("8.3 reject href " ^ String.escaped href))
    [ ""; "javascript:alert(1)"; " JAVASCRIPT:alert(1)"; "java\tscript:alert(1)";
      "data:image/png;base64,AA"; "mailto:a@b.c"; "/a.png\n"; "/a\000.png" ];
  expect_error (link ~link_type:"image/png\n" "icon" "/a.png") "8.4 reject control characters in type";
  expect_error (link ~sizes:"" "icon" "/a.png") "8.4 reject empty sizes";
  let page config =
    let src = { Site_builder.collection = "articles"; rel_path = "articles/a.md"; raw_markdown = "# A\n" } in
    match Site_builder.compile_site ~config ~tokens_json:(In_channel.with_open_bin "../design/tokens.json" In_channel.input_all) [ src ] with
    | Error e -> fail ("8.5 compile: " ^ error_to_string e)
    | Ok plan ->
        List.filter_map (fun (a : Site_builder.output_artifact) ->
          if Filename.check_suffix a.out_path ".html" then Some a.content else None) plan.artifacts
  in
  let default_icon = {|<link rel="icon" type="image/svg+xml" href="/favicon.svg">|} in
  List.iter (fun html -> assert_contains html default_icon "8.5 default favicon without icon links")
    (page default_blog_config);
  let manifest = ok "manifest" "/manifest.json" in
  List.iter (fun html ->
    assert_contains html default_icon "8.5 a manifest alone keeps the default favicon";
    assert_contains html {|<link rel="manifest" href="/manifest.json">|} "8.5 manifest link")
    (page { default_blog_config with head_links = [ manifest ] });
  let icon = ok ~link_type:"image/png" ~sizes:"32x32" "icon" {|/favicons/a"b<c.png|} in
  let apple = ok ~sizes:"180x180" "apple-touch-icon" "/favicons/apple.png" in
  let pages = page { default_docs_config with head_links = [ icon; apple; manifest ] } in
  assert_true (pages <> []) "8.6 pages rendered";
  List.iter (fun html ->
    assert_not_contains html "/favicon.svg" "8.6 an icon link replaces the default favicon";
    assert_contains html
      {|<link rel="icon" type="image/png" sizes="32x32" href="/favicons/a&quot;b&lt;c.png">|}
      "8.6 icon attributes are escaped";
    assert_contains html {|<link rel="apple-touch-icon" sizes="180x180" href="/favicons/apple.png">|}
      "8.6 apple touch icon") pages;
  print_endline "PASS: Head link tests"

(* themeColor, fontDisplay, lazyImages and trailingSlash *)
let test_site_options () =
  (* 9.1 themeColor is a hex color and nothing else *)
  List.iter (fun color ->
    match make_theme_color color with
    | Ok accepted -> assert_eq_str (accepted :> string) color "9.1 hex color kept as written"
    | Error e -> fail ("9.1 accept " ^ color ^ ": " ^ error_to_string e))
    [ "#abc"; "#abcd"; "#7fcfff"; "#7FCFFF"; "#7fcfff80" ];
  List.iter (fun color ->
    let label = "9.1 reject " ^ String.escaped color in
    match make_theme_color color with
    | Error (Config_error reason) -> assert_contains reason "themeColor" (label ^ " names the setting")
    | Error e -> fail (label ^ ": " ^ error_to_string e)
    | Ok _ -> fail label)
    [ ""; "#"; "red"; "#12"; "#12345"; "#1234567"; "#gggggg"; "7fcfff"; " #fff"; "#fff\n";
      "rgb(0,0,0)"; "#fff\"><script>alert(1)</script>" ];

  let tokens_json = In_channel.with_open_bin "../design/tokens.json" In_channel.input_all in
  let compile config sources =
    match Site_builder.compile_site ~config ~tokens_json sources with
    | Ok plan -> plan
    | Error e -> fail ("9 compile: " ^ error_to_string e)
  in
  let find (plan : Site_builder.build_plan) path =
    match List.find_opt (fun (a : Site_builder.output_artifact) -> a.out_path = path) plan.artifacts with
    | Some a -> a.content
    | None -> fail ("9 missing " ^ path)
  in
  let each_page (plan : Site_builder.build_plan) check =
    let pages = List.filter (fun (a : Site_builder.output_artifact) ->
      Filename.check_suffix a.out_path ".html") plan.artifacts in
    assert_true (List.length pages >= 3) "9 home, article and 404 pages rendered";
    List.iter (fun (a : Site_builder.output_artifact) -> check a.out_path a.content) pages
  in
  let post : Site_builder.source_file =
    { collection = "articles"; rel_path = "articles/2026/post.md";
      raw_markdown = "---\ntitle: Post\ndate: 2026-01-02\n---\n\n![alt](/a.png)\n\n![sized](/b.png \"800x450\")\n" }
  in
  let config = { default_blog_config with base_url = "https://example.com" } in
  let build config = compile config [ post ] in

  (* 9.2 themeColor replaces the light and dark pair on every page *)
  let theme_color = Result.get_ok (make_theme_color "#7fcfff") in
  each_page (build { config with theme_color = Some theme_color }) (fun path html ->
    assert_contains html {|<meta name="theme-color" content="#7fcfff">|} ("9.2 theme color on " ^ path);
    assert_not_contains html {|name="theme-color" media=|} ("9.2 default pair replaced on " ^ path));

  (* 9.3 fontDisplay swap loads the font stylesheet with the page *)
  let font = {|href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css">|} in
  each_page (build { config with font_display = Font_swap }) (fun path html ->
    assert_contains html ({|<link rel="stylesheet" crossorigin="anonymous" |} ^ font)
      ("9.3 font stylesheet on " ^ path);
    assert_contains html {|rel="preconnect"|} ("9.3 font preconnect kept on " ^ path);
    assert_not_contains html {|media="print"|} ("9.3 no deferred font stylesheet on " ^ path);
    assert_not_contains html {|as="style"|} ("9.3 no font preload on " ^ path);
    assert_not_contains html "fontDisplay" ("9.3 font-display left to the stylesheet on " ^ path);
    assert_not_contains html "<noscript><link" ("9.3 no no-JS font fallback on " ^ path));

  (* 9.4 lazyImages false drops the loading hints and keeps the dimensions *)
  let article plan = find plan "2026/post/index.html" in
  assert_contains (article (build config)) {|<img loading="lazy" decoding="async" src="/a.png" alt="alt">|}
    "9.4 images deferred by default";
  let eager = article (build { config with lazy_images = false }) in
  assert_contains eager {|<img src="/a.png" alt="alt">|} "9.4 image loads with the page";
  assert_contains eager {|<img width="800" height="450" src="/b.png" alt="sized" title="800x450">|}
    "9.4 dimensions kept";
  assert_not_contains eager "<img loading" "9.4 no loading hint";
  assert_eq_str (Markdown.render ~lazy_images:false "![a](/a.png)").html {|<p><img src="/a.png" alt="a"></p>|}
    "9.4 renderer option";

  (* 9.5 trailingSlash ends a page's own address with a slash *)
  let check_addresses plan ~suffix label =
    let url = "https://example.com/2026/post" ^ suffix in
    let page = article plan in
    assert_contains page ({|<link rel="canonical" href="|} ^ url ^ {|">|}) (label ^ " canonical link");
    assert_contains page ({|<meta property="og:url" content="|} ^ url ^ {|">|}) (label ^ " Open Graph URL");
    assert_contains page ({|"url":"|} ^ url ^ {|"|}) (label ^ " JSON-LD URL");
    assert_contains (find plan "sitemap.xml") ("<loc>" ^ url ^ "</loc>") (label ^ " sitemap entry");
    assert_contains (find plan "sitemap.xml") "<loc>https://example.com/</loc>" (label ^ " home sitemap entry");
    List.iter (fun path ->
      assert_contains (find plan path) {|<link rel="canonical" href="https://example.com/">|}
        (label ^ " home address on " ^ path))
      [ "index.html"; "articles/index.html" ];
    assert_contains (find plan "404.html") {|<link rel="canonical" href="https://example.com/404.html">|}
      (label ^ " file address");
    assert_contains (find plan "index.html") {|href="/2026/post"|} (label ^ " links between pages")
  in
  check_addresses (build config) ~suffix:"" "9.5 default";
  check_addresses (build { config with trailing_slash = true }) ~suffix:"/" "9.5 trailing slash";
  (* A slug named index already has the address "/". *)
  let rooted = compile { config with trailing_slash = true }
      [ post; { collection = "tech"; rel_path = "tech/index.MD"; raw_markdown = "# Index\n" } ] in
  assert_contains (find rooted "sitemap.xml") "<loc>https://example.com/</loc>" "9.5 index address";
  assert_not_contains (find rooted "sitemap.xml") "//</loc>" "9.5 index address has one slash";
  List.iter (fun (a : Site_builder.output_artifact) ->
    if Filename.check_suffix a.out_path ".html" then
      assert_not_contains a.content {|href="https://example.com//"|}
        ("9.5 one slash in the canonical link of " ^ a.out_path)) rooted.artifacts;
  let docs = compile { default_docs_config with base_url = "https://docs.example.com/"; trailing_slash = true }
      [ { collection = "contents"; rel_path = "contents/index.md"; raw_markdown = "# Home\n" };
        { collection = "contents"; rel_path = "contents/guide.md"; raw_markdown = "# Guide\n" } ] in
  assert_contains (find docs "contents/guide/index.html")
    {|<link rel="canonical" href="https://docs.example.com/contents/guide/">|} "9.5 docs page address";
  assert_contains (find docs "sitemap.xml") "<loc>https://docs.example.com/contents/guide/</loc>"
    "9.5 docs sitemap entry";
  assert_not_contains (find docs "sitemap.xml") "//</loc>" "9.5 no doubled slash";
  print_endline "PASS: Site option tests"

let test_public_files () =
  let artifact out_path content : Site_builder.output_artifact = { out_path; content } in
  let generated = [ artifact "index.html" "home"; artifact "post/index.html" "post";
                    artifact "_headers" "/*\n  X-Frame-Options: DENY\n";
                    artifact "favicon.svg" "<svg/>"; artifact "robots.txt" "User-agent: *\n";
                    artifact "assets/subux-theme.css" "css" ] in
  let merge = Site_builder.merge_public_files ~generated in
  let expect_error public message = match merge public with
    | Error (Config_error reason) -> assert_contains reason "publicDir" (message ^ " names the field")
    | Error e -> fail (message ^ ": " ^ error_to_string e)
    | Ok _ -> fail message
  in
  let binary = "\x89PNG\r\n\x1a\n\000\255" in
  begin match merge [ artifact "favicons/icon.png" binary; artifact "service-worker.js" "sw";
                      artifact "_headers" "/service-worker.js\n  Cache-Control: no-store\n";
                      artifact "favicon.svg" "<svg id=\"own\"/>"; artifact "robots.txt" "" ] with
  | Error e -> fail ("6.1 merge public files: " ^ error_to_string e)
  | Ok merged ->
      let find path = match List.find_all (fun (a : Site_builder.output_artifact) -> a.out_path = path) merged with
        | [ a ] -> a.content
        | found -> fail (Printf.sprintf "6.1 expected one %s, found %d" path (List.length found))
      in
      assert_eq_str (find "favicons/icon.png") binary "6.1 binary bytes are copied unchanged";
      assert_eq_str (find "service-worker.js") "sw" "6.1 new root files are added";
      assert_eq_str (find "_headers")
        "/*\n  X-Frame-Options: DENY\n/service-worker.js\n  Cache-Control: no-store\n"
        "6.2 public _headers follow the generated rules";
      assert_eq_str (find "favicon.svg") "<svg id=\"own\"/>" "6.3 public favicon replaces the default";
      assert_eq_str (find "robots.txt") "" "6.3 public robots.txt replaces the default";
      assert_eq_str (find "post/index.html") "post" "6.1 rendered pages are retained";
      assert_true (List.length merged = List.length generated + 2) "6.1 no extra artifacts"
  end;
  begin match Site_builder.merge_public_files ~generated:[ artifact "_headers" "/*\n  A: b" ]
                [ artifact "_headers" "/x\n  C: d\n" ] with
  | Ok [ { content; _ } ] -> assert_eq_str content "/*\n  A: b\n/x\n  C: d\n" "6.2 rules stay on separate lines"
  | _ -> fail "6.2 merge headers without a trailing newline"
  end;
  begin match Site_builder.merge_public_files ~generated:[] [ artifact "_headers" "h" ] with
  | Ok [ { out_path = "_headers"; content = "h" } ] -> ()
  | _ -> fail "6.2 public _headers is kept when none is generated"
  end;
  List.iter (fun path -> expect_error [ artifact path "x" ] ("6.4 reject collision: " ^ path))
    [ "index.html"; "post/index.html"; "assets/subux-theme.css"; "post"; "assets";
      "index.html/child"; "favicon.svg/child" ];
  expect_error [ artifact "dir" "file"; artifact "dir/file" "nested" ] "6.4 reject public file/directory conflict";
  List.iter (fun path -> expect_error [ artifact path "x" ] ("6.6 reject case-only collision: " ^ path))
    [ "Index.html"; "POST/index.html"; "Assets/subux-theme.css"; "_HEADERS"; "Favicon.svg" ];
  expect_error [ artifact "Notes.txt" "a"; artifact "notes.txt" "b" ] "6.6 reject case-only public duplicates";
  List.iter (fun path -> expect_error [ artifact path "x" ] ("6.5 reject unsafe path: " ^ String.escaped path))
    [ ""; "/abs"; "../escape"; "a/../b"; "./a"; "a//b"; "a/"; "a\\b"; "a\000b"; "a\nb" ];
  print_endline "PASS: Public file passthrough tests"

(* Run the CLI for at most two seconds; [None] means it was killed. *)
let run_cli_bounded cli ~log args =
  let output = Unix.openfile log [ Unix.O_WRONLY; Unix.O_CREAT; Unix.O_TRUNC ] 0o600 in
  let pid = Unix.create_process cli (Array.of_list (cli :: args)) Unix.stdin output output in
  Unix.close output;
  let rec wait remaining =
    let finished, status = Unix.waitpid [ Unix.WNOHANG ] pid in
    if finished <> 0 then Some status
    else if remaining = 0 then begin
      Unix.kill pid Sys.sigkill;
      ignore (Unix.waitpid [] pid);
      None
    end else begin
      ignore (Unix.select [] [] [] 0.01);
      wait (remaining - 1)
    end
  in
  let status = wait 200 in
  (status, In_channel.with_open_bin log In_channel.input_all)

(* Exercise CLI I/O boundaries with real files and a bounded child process.
   In particular a FIFO must be rejected before opening it for reading. *)
let test_cli_assets () =
  let cli = Unix.realpath Sys.argv.(1) in
  let input = Filename.temp_file "subux-assets-" "" in
  Sys.remove input;
  Unix.mkdir input 0o700;
  let outside = Filename.temp_file "subux-outside-" ".css" in
  let path name = Filename.concat input name in
  let write name content =
    Out_channel.with_open_bin (path name) (fun ch -> Out_channel.output_string ch content)
  in
  let cleanup () =
    List.iter (fun name -> try Sys.remove (path name) with Sys_error _ -> ())
      [ "subux.json"; "post.md"; "site.css"; "site.js"; "internal.css";
        "external.css"; "blocked.pipe"; "output.log" ];
    Sys.remove outside;
    Unix.rmdir input
  in
  let results = Fun.protect ~finally:cleanup (fun () ->
    write "post.md" "# Asset fixture\n";
    write "site.css" "/* regular stylesheet */";
    write "site.js" "/* regular module */";
    let run key value expected label =
      write "subux.json" (Json_parser.to_string (Json_parser.Object [ key, value ]));
      let status, log = run_cli_bounded cli ~log:(path "output.log")
          [ "check"; "-i"; input; "--tokens"; "../design/tokens.json" ] in
      (label, key, status, log, expected)
    in
    let posix = Sys.os_type <> "Win32" in
    if posix then begin
      Unix.symlink (path "site.css") (path "internal.css");
      Unix.symlink outside (path "external.css");
      Unix.mkfifo (path "blocked.pipe") 0o600
    end;
    List.concat_map (fun key ->
      [ run key (Json_parser.String (if key = "customCss" then "site.css" else "site.js")) 0 "regular asset";
        run key (Json_parser.Bool true) 1 "invalid asset type";
        run key (Json_parser.String "../outside.css") 1 "asset traversal";
        run key (Json_parser.String outside) 1 "absolute asset path" ]
      @ if posix then
          [ run key (Json_parser.String "internal.css") 0 "internal asset symlink";
            run key (Json_parser.String "external.css") 1 "external asset symlink";
            run key (Json_parser.String "blocked.pipe") 1 "FIFO asset must not block" ]
        else []) [ "customCss"; "customJs" ]
    @ List.map (fun (value, expected, label) ->
        run "headLinks" (Result.get_ok (Json_parser.parse value)) expected label)
      [ ({|[{"rel":"icon","href":"/favicons/a.png","type":"image/png","sizes":"32x32"},{"rel":"manifest","href":"/manifest.json"}]|}, 0, "valid head links");
        ({|{"rel":"icon","href":"/a.png"}|}, 1, "headLinks must be an array");
        ({|["/a.png"]|}, 1, "entries must be objects");
        ({|[{"rel":"icon"}]|}, 1, "href is required");
        ({|[{"href":"/a.png"}]|}, 1, "rel is required");
        ({|[{"rel":"icon","href":"/a.png","onload":"alert(1)"}]|}, 1, "unknown attribute");
        ({|[{"rel":"stylesheet","href":"/a.css"}]|}, 1, "rel outside the allowlist");
        ({|[{"rel":"icon","href":"javascript:alert(1)"}]|}, 1, "script URL");
        ({|[{"rel":"icon","href":"/a.png","sizes":32}]|}, 1, "non-string attribute") ]
    @ List.map (fun (key, value, expected, label) ->
        run key (Result.get_ok (Json_parser.parse value)) expected label)
      [ ("themeColor", {|"#7fcfff"|}, 0, "hex color");
        ("themeColor", "null", 0, "null keeps the default");
        ("themeColor", {|"red"|}, 1, "color name");
        ("themeColor", {|"#fff\"><script>alert(1)</script>"|}, 1, "markup");
        ("themeColor", "8388607", 1, "non-string color");
        ("fontDisplay", {|"optional"|}, 0, "optional");
        ("fontDisplay", {|"swap"|}, 0, "swap");
        ("fontDisplay", {|"block"|}, 1, "unknown font display");
        ("fontDisplay", "true", 1, "non-string font display");
        ("lazyImages", "false", 0, "eager images");
        ("lazyImages", {|"false"|}, 1, "non-boolean flag");
        ("trailingSlash", "true", 0, "trailing slash");
        ("trailingSlash", "1", 1, "non-boolean flag") ])
  in
  List.iter (fun (label, key, status, log, expected) ->
    assert_true (status = Some (Unix.WEXITED expected)) (key ^ ": " ^ label ^ "\n" ^ log);
    if expected <> 0 then assert_contains log key (label ^ " identifies the asset field")) results;
  print_endline "PASS: CLI custom asset boundary tests"

(* Without --tokens and without tokens in the input or the working directory,
   the CLI reads the tokens shipped beside the executable. *)
let test_cli_bundled_tokens () =
  let cli = Unix.realpath Sys.argv.(1) in
  let tokens = In_channel.with_open_bin "../design/tokens.json" In_channel.input_all in
  let root = Filename.temp_file "subux-bundled-" "" in
  Sys.remove root;
  Unix.mkdir root 0o700;
  let path rel = Filename.concat root rel in
  let write rel content =
    Out_channel.with_open_bin (path rel) (fun ch -> Out_channel.output_string ch content)
  in
  let rec remove p =
    match (Unix.lstat p).Unix.st_kind with
    | Unix.S_DIR -> Array.iter (fun n -> remove (Filename.concat p n)) (Sys.readdir p); Unix.rmdir p
    | _ -> Unix.unlink p
  in
  Fun.protect ~finally:(fun () -> remove root) (fun () ->
    List.iter (fun dir -> Unix.mkdir (path dir) 0o700) [ "release"; "release/design"; "site" ];
    write "release/subux" (In_channel.with_open_bin cli In_channel.input_all);
    Unix.chmod (path "release/subux") 0o700;
    write "site/post.md" "# Post\n";
    let check label expected =
      let status, log = run_cli_bounded (path "release/subux") ~log:(path "output.log")
          [ "check"; "-i"; path "site" ] in
      assert_true (status = Some (Unix.WEXITED expected)) (label ^ "\n" ^ log);
      log
    in
    assert_true (not (Sys.file_exists "design/tokens.json")) "10 no tokens in the working directory";
    assert_contains (check "10.1 no tokens anywhere" 1) "design/tokens.json"
      "10.1 names the missing tokens";
    write "release/design/tokens.json" tokens;
    ignore (check "10.2 tokens beside the executable" 0);
    if Sys.os_type <> "Win32" then begin
      Unix.mkdir (path "bin") 0o700;
      Unix.symlink (path "release/subux") (path "bin/subux");
      let status, log = run_cli_bounded (path "bin/subux") ~log:(path "output.log")
          [ "check"; "-i"; path "site" ] in
      assert_true (status = Some (Unix.WEXITED 0)) ("10.2 executable reached through a link\n" ^ log)
    end;
    (* Tokens in the working directory come before the bundled ones. *)
    List.iter (fun dir -> Unix.mkdir (path dir) 0o700) [ "cwd"; "cwd/design" ];
    write "cwd/design/tokens.json" "{";
    let home = Sys.getcwd () in
    Sys.chdir (path "cwd");
    Fun.protect ~finally:(fun () -> Sys.chdir home) (fun () ->
      ignore (check "10.3 tokens in the working directory take precedence" 1));
    Unix.mkdir (path "site/design") 0o700;
    write "site/design/tokens.json" "{";
    ignore (check "10.4 tokens in the input take precedence" 1));
  print_endline "PASS: CLI bundled tokens tests"

(* Public files are copied, never rendered, and links, special files and
   paths outside the input directory are rejected without blocking. *)
let test_cli_public_dir () =
  let cli = Unix.realpath Sys.argv.(1) in
  let tokens = Unix.realpath "../design/tokens.json" in
  let root = Filename.temp_file "subux-public-" "" in
  Sys.remove root;
  Unix.mkdir root 0o700;
  let path rel = Filename.concat root rel in
  let rec mkdir_p dir =
    if not (Sys.file_exists dir) then (mkdir_p (Filename.dirname dir); Unix.mkdir dir 0o755)
  in
  let write rel content =
    mkdir_p (Filename.dirname (path rel));
    Out_channel.with_open_bin (path rel) (fun ch -> Out_channel.output_string ch content)
  in
  let read rel = In_channel.with_open_bin (path rel) In_channel.input_all in
  let rec remove p =
    match (Unix.lstat p).Unix.st_kind with
    | Unix.S_DIR -> Array.iter (fun n -> remove (Filename.concat p n)) (Sys.readdir p); Unix.rmdir p
    | _ -> Unix.unlink p
  in
  Fun.protect ~finally:(fun () -> remove root) (fun () ->
    let site = "site" in
    let build ?(cmd = "build") ?(out = "out") ~expect label =
      let status, log = run_cli_bounded cli ~log:(path "output.log")
          [ cmd; "-i"; path site; "-o"; path out; "--mode"; "docs"; "--tokens"; tokens ] in
      assert_true (status = Some (Unix.WEXITED expect)) (label ^ "\n" ^ log);
      log
    in
    let config json = write (site ^ "/subux.json") json in
    (* Docs mode without contents/ scans the input root, so public Markdown
       would become a page if the public directory were not excluded. *)
    write (site ^ "/index.md") "# Home\n";
    write (site ^ "/guide.md") "# Guide\n";
    write (site ^ "/public/notes.md") "# Raw note\n";
    write (site ^ "/public/favicons/icon.png") "\x89PNG\000\255";
    write (site ^ "/public/_headers") "/service-worker.js\n  Cache-Control: no-store\n";
    write (site ^ "/public/.DS_Store") "finder";
    write (site ^ "/public/favicons/.DS_Store") "finder";
    write (site ^ "/public/.well-known/security.txt") "Contact: mailto:a@example.com\n";
    write (site ^ "/public/.well-known/.draft") "unpublished";
    config "{\"baseUrl\":\"https://example.com\"}";
    ignore (build ~expect:0 "7.1 default public directory");
    assert_eq_str (read "out/favicons/icon.png") "\x89PNG\000\255" "7.1 public bytes copied";
    assert_eq_str (read "out/notes.md") "# Raw note\n" "7.1 public Markdown copied verbatim";
    assert_true (not (Sys.file_exists (path "out/public"))) "7.1 public Markdown is not rendered";
    assert_true (Sys.file_exists (path "out/guide/index.html")) "7.1 root Markdown still rendered";
    assert_contains (read "out/_headers") "X-Frame-Options: DENY" "7.1 generated headers kept";
    assert_true (String.ends_with ~suffix:"\n/service-worker.js\n  Cache-Control: no-store\n"
                   (read "out/_headers")) "7.1 public headers appended";
    assert_true (not (Sys.file_exists (path "out/.DS_Store"))) "7.8 root dotfiles are not published";
    assert_true (not (Sys.file_exists (path "out/favicons/.DS_Store")))
      "7.8 nested dotfiles are not published";
    assert_eq_str (read "out/.well-known/security.txt") "Contact: mailto:a@example.com\n"
      "7.8 .well-known is still published";
    assert_true (not (Sys.file_exists (path "out/.well-known/.draft")))
      "7.8 dotfiles inside .well-known are not published";
    if Sys.os_type <> "Win32" then begin
      (* A skipped entry is never opened, so a hidden link cannot leak a file. *)
      write "secret.txt" "outside the input";
      Unix.symlink (path "secret.txt") (path (site ^ "/public/.hidden-link"));
      ignore (build ~out:"out-hidden" ~expect:0 "7.8 a hidden link is skipped, not followed");
      assert_true (not (Sys.file_exists (path "out-hidden/.hidden-link")))
        "7.8 a hidden link is not published"
    end;
    write (site ^ "/static/robots.txt") "User-agent: *\nDisallow: /\n";
    config "{\"publicDir\":\"static\"}";
    ignore (build ~out:"out2" ~expect:0 "7.2 configured public directory");
    assert_eq_str (read "out2/robots.txt") "User-agent: *\nDisallow: /\n" "7.2 configured directory used";
    assert_true (not (Sys.file_exists (path "out2/favicons"))) "7.2 default directory not copied";
    assert_true (Sys.file_exists (path "out2/public/notes/index.html"))
      "7.2 an unconfigured public folder is ordinary content";
    write (site ^ "/stray/public") "a file, not a directory";
    let status, log = run_cli_bounded cli ~log:(path "output.log")
        [ "check"; "-i"; path (site ^ "/stray"); "--tokens"; tokens ] in
    assert_true (status = Some (Unix.WEXITED 0)) ("7.2 a default public file is ignored\n" ^ log);
    config "{\"publicDir\":null}";
    ignore (build ~out:"out3" ~expect:0 "7.3 public directory disabled");
    assert_true (not (Sys.file_exists (path "out3/favicons"))) "7.3 nothing copied when disabled";
    write "elsewhere/keep.txt" "keep";
    List.iter (fun (value, label) ->
      config (Printf.sprintf "{\"publicDir\":%s}" value);
      assert_contains (build ~cmd:"check" ~expect:1 label) "publicDir" (label ^ " names the field"))
      [ ("true", "7.4 non-string publicDir");
        ("\"\"", "7.4 empty publicDir");
        ("\"../elsewhere\"", "7.4 publicDir traversal");
        (Printf.sprintf "%S" (path (site ^ "/static")), "7.4 absolute publicDir");
        ("\"missing\"", "7.4 missing configured publicDir");
        ("\"guide.md\"", "7.4 publicDir must be a directory") ];
    write (site ^ "/public/index.html") "shadow";
    config "{}";
    assert_contains (build ~cmd:"check" ~expect:1 "7.5 collision") "index.html" "7.5 collision names the file";
    Unix.unlink (path (site ^ "/public/index.html"));
    if Sys.os_type <> "Win32" then begin
      Unix.symlink (path "elsewhere") (path (site ^ "/outside-link"));
      config "{\"publicDir\":\"outside-link\"}";
      ignore (build ~cmd:"check" ~expect:1 "7.6 publicDir symlink outside the input");
      config "{}";
      Unix.symlink (path "elsewhere/keep.txt") (path (site ^ "/public/linked.txt"));
      ignore (build ~cmd:"check" ~expect:1 "7.6 symlink inside publicDir");
      Unix.unlink (path (site ^ "/public/linked.txt"));
      Unix.mkfifo (path (site ^ "/public/blocked.pipe")) 0o600;
      ignore (build ~cmd:"check" ~expect:1 "7.7 FIFO in publicDir must not block")
    end);
  print_endline "PASS: CLI public directory boundary tests"

(* Markdown discovery skips links it cannot follow, never loops on directory
   cycles, and never opens special files, while still following valid links. *)
let test_cli_discovery_links () =
  if Sys.os_type <> "Win32" then begin
    let cli = Unix.realpath Sys.argv.(1) in
    let tokens = Unix.realpath "../design/tokens.json" in
    let root = Filename.temp_file "subux-links-" "" in
    Sys.remove root;
    Unix.mkdir root 0o700;
    let path rel = Filename.concat root rel in
    let rec mkdir_p dir =
      if not (Sys.file_exists dir) then (mkdir_p (Filename.dirname dir); Unix.mkdir dir 0o755)
    in
    let write rel content =
      mkdir_p (Filename.dirname (path rel));
      Out_channel.with_open_bin (path rel) (fun ch -> Out_channel.output_string ch content)
    in
    let rec remove p =
      match (Unix.lstat p).Unix.st_kind with
      | Unix.S_DIR -> Array.iter (fun n -> remove (Filename.concat p n)) (Sys.readdir p); Unix.rmdir p
      | _ -> Unix.unlink p
    in
    Fun.protect ~finally:(fun () -> remove root) (fun () ->
      (* Docs mode without contents/ scans the whole input directory. *)
      write "site/index.md" "# Home\n";
      write "site/guide.md" "# Guide\n";
      write "shared/extra.md" "# Extra\n";
      Unix.symlink (path "shared") (path "site/linked");
      Unix.symlink (path "missing.md") (path "site/broken.md");
      Unix.symlink (path "missing-dir") (path "site/gone");
      Unix.symlink (path "site") (path "site/loop");
      Unix.mkfifo (path "site/pipe.md") 0o600;
      let status, log = run_cli_bounded cli ~log:(path "output.log")
          [ "build"; "-i"; path "site"; "-o"; path "out"; "--mode"; "docs"; "--tokens"; tokens ] in
      assert_true (status = Some (Unix.WEXITED 0)) ("9.1 discovery survives unusable links\n" ^ log);
      assert_contains log "Built 3 entries" "9.2 each document is discovered once";
      assert_true (Sys.file_exists (path "out/guide/index.html")) "9.2 regular documents are built";
      assert_true (Sys.file_exists (path "out/linked/extra/index.html"))
        "9.3 valid directory links are still followed";
      assert_true (not (Sys.file_exists (path "out/loop"))) "9.4 directory cycles are not expanded";
      assert_true (not (Sys.file_exists (path "out/pipe"))) "9.5 special files are not rendered");
    print_endline "PASS: CLI Markdown discovery link tests"
  end

let test_lighthouse_tasks () =
  let tokens_json = In_channel.with_open_text "../design/tokens.json" In_channel.input_all in
  let css = match Token_compiler.compile_full_stylesheet tokens_json with
    | Ok css -> css | Error e -> fail (error_to_string e) in
  let minified = Token_compiler.inline_stylesheet css in
  Printf.printf "CSS: %d -> %d bytes (%.1f%% reduction)\n" (String.length css)
    (String.length minified) (100. *. (1. -. float_of_int (String.length minified) /. float_of_int (String.length css)));
  assert_eq_str (Token_compiler.minify_css minified) minified "102 idempotent minification";
  assert_eq_str (Token_compiler.minify_css {|/* comment */ .a :hover, .b { font-family: "Pretendard Variable"; width: calc(100% - 2px); content: "/* literal */ \""; }|})
    {|.a :hover,.b{font-family:"Pretendard Variable";width:calc(100% - 2px);content:"/* literal */ \"";}|}
    "102 preserve descendant selector, math, quoted spaces and escapes";
  assert_eq_str (Token_compiler.minify_css {|a { background: url(https://example.com/a/*/image.svg); content: "/* keep */"; }|})
    {|a{background:url(https://example.com/a/*/image.svg);content:"/* keep */";}|}
    "102 preserve comment-looking URL and string bytes";
  assert_contains (Markdown.render ~heading_base:2 "# main-content").html
    "id=\"main-content-1\"" "402 reserve template IDs";
  let standalone = Markdown.render "## Section\n\n#### Subsection\n\n### Included in TOC" in
  assert_contains standalone.html "<h2 id=\"section\">" "402 standalone headings retain source levels";
  assert_contains standalone.html "<h4 id=\"subsection\">" "402 standalone render preserves CommonMark hierarchy";
  assert_true (List.map (fun (t : toc_item) -> t.level) standalone.toc = [2; 3])
    "402 standalone TOC retains the existing h2/h3 contract";
  let critical = Token_compiler.critical_stylesheet
    ~html:"<main class=\"article-content\"><p><a href=\"/\">link</a></p><div id=\"jt-search-modal\"><ul class=\"jt-sidebar-list\"></ul></div></main>" css in
  assert_not_contains critical ".jt-navbar{" "102 remove unrelated page rules";
  assert_contains critical ".jt-sidebar-link{" "102 retain dynamically inserted search links";
  assert_contains critical "light-dark(" "102 fold repeated theme colors";
  assert_true (String.length critical * 100 < String.length css * 50) "102 critical CSS >50% reduction";
  let footnote = Markdown.render ~heading_base:2 "Text[^1]\n\n[^1]: # Footnote heading" in
  assert_not_contains footnote.html "<h1" "402 footnote headings normalized";
  assert_contains footnote.html "id=\"footnote-label\"" "402 footnote description target";
  assert_not_contains css "@import" "101 no render-blocking imports";
  assert_contains css "--sx-color-code-comment: #57606a" "401 accessible code comment token";
  assert_not_contains css ".callout-title { color: var(--sx-color-callout-" "401 no low contrast title";
  assert_contains css ".jt-theme-toggle::before { content: \"◐\"; }"
    "default theme switch keeps its visible icon";
  List.iter (fun cls -> assert_contains css ("." ^ cls) ("302 styled class " ^ cls))
    ["jt-navbar"; "jt-navbar-inner"; "jt-brand"; "jt-nav-links"; "jt-nav-link";
     "jt-search-btn"; "jt-theme-toggle"; "jt-search-modal"; "jt-search-dialog";
     "jt-search-input"; "jt-sidebar-list"; "jt-sidebar"; "jt-sidebar-group";
     "jt-sidebar-title"; "jt-sidebar-link"; "jt-outline"; "jt-outline-title";
     "jt-doc-layout"; "jt-doc-main"; "jt-doc-footer"; "jt-pager-link";
     "jt-pager-label"; "jt-pager-title"; "jt-hero"; "jt-hero-name"; "jt-hero-text";
     "jt-hero-tagline"; "jt-hero-actions"; "jt-btn"; "jt-btn-brand"; "jt-btn-alt";
     "jt-features"; "jt-feature-card"];
  List.iter (fun rule -> assert_contains css rule ("303 metric fallback " ^ rule))
    ["@font-face"; "Subux Gothic Fallback"; "size-adjust:"; "ascent-override:";
     "descent-override:"; "local(\"Apple SD Gothic Neo\")"; "local(\"Malgun Gothic\")"];
  assert_eq_str (Site_builder.content_hash "") "84222325" "103 FNV-1a empty vector";
  assert_eq_str (Site_builder.content_hash "hello") "80aabd0b" "103 FNV-1a hello vector";
  let md = Markdown.render ~heading_base:2 "# Title\n\n#### Jump\n\n## Reset\n\n> ##### Quote\n\n- ###### List\n\n![image](/image.png \"800x450\")\n\n> [!warning]- Warning\n> hidden body" in
  assert_not_contains md.html "<h1" "402 body h1 demoted";
  assert_contains md.html "<h2 id=\"title\">" "402 first heading h2";
  assert_contains md.html "<h3 id=\"jump\">" "402 forward jump normalized";
  assert_contains md.html "<h3 id=\"quote\">" "402 nested quote normalized";
  assert_contains md.html "<h4 id=\"list\">" "402 nested list normalized";
  assert_contains md.html "loading=\"lazy\" decoding=\"async\" width=\"800\" height=\"450\"" "301 image dimensions";
  assert_contains md.html "<details class=\"callout-warning\"" "203 native folding";
  assert_contains md.html "<summary class=\"callout-title\"" "203 keyboard operable summary";
  assert_not_contains md.html " open" "203 minus is initially closed";
  assert_contains (Markdown.render "> [!tip]+ Tip\n> body").html " open>" "203 plus is initially open";
  assert_not_contains (Markdown.render "![bad](/image.png \"800x-1\")").html " width=" "301 invalid dimensions omitted";
  let source : Site_builder.source_file = {collection="articles"; rel_path="articles/hello.md";
    raw_markdown="---\ntitle: Safe title\ndate: 2026-10-28\n---\n# Body\n\nText\n\n```mermaid\ngraph LR; A-->B\n```"} in
  let compile config sources = match Site_builder.compile_site ~config ~tokens_json sources with
    | Ok p -> p | Error e -> fail (error_to_string e) in
  let find (plan : Site_builder.build_plan) path =
    (List.find (fun (a : Site_builder.output_artifact) -> a.out_path = path) plan.artifacts).content in
  let anchored_entry extra =
    match Site_builder.parse_source_file {source with raw_markdown=
      "---\ntitle: Page title\n" ^ extra ^ "---\n# **Page title**\n\n[Back to title](#page-title)\n\n## Page title"} with
    | Ok entry -> entry | Error e -> fail (error_to_string e) in
  let anchored = anchored_entry "" in
  let hero = anchored_entry "layout: home\nhero:\n  name: Landing title\n" in
  List.iter (fun (html, heading) ->
      assert_contains html heading "template H1 preserves the removed Markdown title anchor";
      assert_contains html "href=\"#page-title\"" "title fragment links remain intact";
      assert_contains html "<h2 id=\"page-title-1\">" "body heading does not reuse the title ID")
    [Site_builder.render_blog_article ~config:default_blog_config ~series:None anchored,
       "<h1 id=\"page-title\">";
     Site_builder.render_docs_page ~config:default_docs_config ~all_docs:[anchored] anchored,
       "<h1 id=\"page-title\">";
     Site_builder.render_docs_home ~config:default_docs_config anchored,
       "<h1 class=\"jt-hero-name\" id=\"page-title\">";
     Site_builder.render_docs_home ~config:default_docs_config hero,
       "<h1 class=\"jt-hero-name\" id=\"page-title\">"];
  assert_contains css ".jt-outline a {\n  display: block;\n  padding: 4px var(--sx-space-2);\n  color: var(--sx-color-link);\n  text-decoration: underline;"
    "default outline uses the link token with a non-color indicator";
  let docs_html = find (compile default_docs_config
      [{source with collection="contents"; rel_path="contents/guide.md"}]) "contents/guide/index.html" in
  assert_contains css "a.jt-nav-link[aria-current='page'] {\n  font-weight: 600;\n}"
    "active navbar link includes a non-color weight indicator";
  assert_contains docs_html "if (event.target.closest('a[href]')) closeMenu();"
    "mobile navigation closes when a link is activated";
  assert_contains docs_html "window.addEventListener('hashchange', closeMenu);"
    "mobile navigation closes on same-document hash navigation";
  assert_contains docs_html ".jt-navbar:has(" "critical CSS retains the open-menu header override";
  assert_contains docs_html "overflow-y:auto" "critical CSS retains scrollable dialog rules";
  assert_contains css "max-height: calc(100dvh - 7rem - var(--sx-space-2)); overflow-y: auto"
    "mobile outline uses token spacing and scrolls within the dynamic viewport";
  assert_contains docs_html "max-height:calc(100vh - 7rem - var("
    "critical CSS retains the outline viewport fallback";
  assert_contains docs_html "max-height:calc(100dvh - 7rem - var("
    "critical CSS retains the dynamic viewport constraint with optimized token aliases";
  let collision_entry = anchored_entry "" in
  let collision_entry = {collision_entry with rendered=Markdown.render ~heading_base:2
      "## jt-outline\n\n## jt-outline-toggle\n\n## jt-main-nav"} in
  let collision_html = Site_builder.render_docs_page ~config:default_docs_config
      ~all_docs:[collision_entry] collision_entry in
  assert_contains collision_html "<aside id=\"jt-outline\"" "outline retains its template ID";
  List.iter (fun id ->
    assert_contains collision_html ("<h2 id=\"" ^ id ^ "-1\">")
      "docs headings cannot shadow runtime control lookups";
    assert_contains collision_html ("href=\"#" ^ id ^ "-1\"")
      "outline links point at the disambiguated heading")
    ["jt-outline"; "jt-outline-toggle"; "jt-main-nav"];
  List.iter (fun mode ->
    let config = {(if mode = Docs_mode then default_docs_config else default_blog_config) with mode} in
    let plan = compile config [source] in
    List.iter (fun (a : Site_builder.output_artifact) ->
      if String.ends_with ~suffix:".html" a.out_path then begin
        let rec count_h1 i count =
          if i + 3 >= String.length a.content then count
          else count_h1 (i + 1) (if String.sub a.content i 3 = "<h1" then count + 1 else count) in
        assert_true (count_h1 0 0 = 1) "402 exactly one h1 per template";
        assert_contains a.content "data-sx-inline=\"true\"" "102 inline compiled styles on every page";
        assert_contains a.content "rel=\"preconnect\"" "101 font preconnect";
        assert_contains a.content "media=\"print\"" "101 non-blocking font stylesheet";
        assert_contains a.content "<noscript>" "101 no-JS font fallback";
        assert_contains a.content "<body><a href=\"#main-content\" class=\"skip-link\">" "402 first child skip link";
        assert_contains a.content "id=\"main-content\"" "402 skip target";
        assert_contains a.content "prefers-color-scheme: light" "403 light theme-color";
        assert_contains a.content "prefers-color-scheme: dark" "403 dark theme-color";
        assert_contains a.content "property=\"og:title\"" "403 OpenGraph";
        assert_contains a.content "name=\"twitter:card\"" "403 Twitter card";
        assert_not_contains a.content "href=\"/assets/subux-theme.css\"" "102 no blocking theme request"
      end) plan.artifacts;
    assert_contains (find plan "_headers") "immutable" "103 immutable fingerprint cache";
    assert_contains (find plan "_headers") "nosniff" "103 security headers";
    assert_contains (find plan "robots.txt") "/sitemap.xml" "403 robots sitemap";
    let external_plan = compile {config with inline_css=false} [source] in
    let href = "/assets/subux-theme." ^ Site_builder.content_hash (Token_compiler.minify_css css) ^ ".css" in
    assert_contains (find external_plan "index.html") ("href=\"" ^ href ^ "\"") "103 fingerprint reference";
    assert_eq_str (find external_plan (String.sub href 1 (String.length href - 1))) (Token_compiler.minify_css css) "103 hashed CSS artifact"
  ) [Blog_mode; Docs_mode; Unified_mode];
  let plan = compile default_blog_config [source] in
  let article = find plan "hello/index.html" in
  assert_contains article "application/ld+json" "403 structured article";
  assert_contains article "\"datePublished\":\"2026-10-28\"" "403 article date";
  assert_contains article "IntersectionObserver" "201 viewport-lazy Mermaid";
  assert_contains article "rootMargin:'200px'" "201 viewport proximity";
  assert_contains article "observer.disconnect()" "201 disconnect before import";
  assert_contains article "getComputedStyle(probe).color" "201 resolve light-dark colors before Mermaid";
  assert_contains article "primaryColor:color('active-fill')" "201 Mermaid follows primary or accent theme";
  let unified_source = {source with collection="contents"; rel_path="contents/guide.md"} in
  let unified_plan = compile {default_blog_config with mode=Unified_mode} [source; unified_source] in
  assert_contains (find unified_plan "contents/guide/index.html") "jt-doc-main" "302 unified doc routes preserve contents prefix";
  assert_contains (find unified_plan "tech/index.html") "data-tab-panel=\"tech\"" "202 unified static tabs";
  assert_not_contains (find (compile {default_blog_config with enable_search=false} [source]) "index.html") "id=\"jt-search-open\"" "204 search can be disabled";
  assert_contains (find plan "index.html") "fontDisplay='optional'" "303 prevent late font swap";
  assert_contains (find plan "index.html") "history.pushState" "202 synchronous URL-preserving tabs";
  assert_contains (find plan "tech/index.html") "data-tab-panel=\"tech\"" "202 no-JS static tab";
  let hostile = {source with raw_markdown="---\ntitle: '</script><script>alert(1)</script>'\n---\nBody"} in
  let hostile_html = find (compile default_blog_config [hostile]) "hello/index.html" in
  assert_not_contains hostile_html "</script><script>alert(1)" "403 JSON-LD raw-text injection blocked";
  assert_contains hostile_html "\\u003c/script>" "403 JSON-LD less-than escaped";
  let long_sources = List.init 120 (fun i -> {source with
    rel_path=Printf.sprintf "articles/post-%d.md" i;
    raw_markdown="---\ntitle: 검색 제목\n---\n## 한글 검색\n\n" ^ String.concat "\n\t " (List.init 1000 (fun _ -> {|한글 😊 \"|}))}) in
  let large = find (compile default_blog_config long_sources) "search-index.json" in
  assert_true (String.length large < 20000) "204 120-entry UTF-8 search index <20KB";
  assert_true (String.is_valid_utf_8 large) "204 UTF-8 prefixes remain valid";
  begin match Json_parser.parse large with
  | Ok (Json_parser.Array items) -> assert_true (List.length items = 120) "204 all entries retained"
  | Ok _ | Error _ -> fail "204 valid compact JSON"
  end;
  assert_true (String.length minified * 100 <= String.length css * 70) "102 >=30% inline CSS reduction";
  print_endline "PASS: Lighthouse task regressions"

(* ==========================================================================
   10. Nested sidebar: recursive subux.json categories and directory trees
   ========================================================================== *)

let find_from (haystack : string) (needle : string) (start : int) : int option =
  let hlen = String.length haystack and nlen = String.length needle in
  let rec loop i =
    if i + nlen > hlen then None
    else if String.sub haystack i nlen = needle then Some i
    else loop (i + 1)
  in
  loop start

let count_occurrences (haystack : string) (needle : string) : int =
  let rec loop start n =
    match find_from haystack needle start with
    | Some i -> loop (i + String.length needle) (n + 1)
    | None -> n
  in
  loop 0 0

(* The document sidebar of a rendered page, from its opening tag to its end. *)
let sidebar_of (page : string) (label : string) : string =
  match find_from page "<aside id=\"jt-sidebar\"" 0 with
  | None -> fail (label ^ ": page has no document sidebar")
  | Some start -> (
      match find_from page "</aside>" start with
      | Some stop -> String.sub page start (stop - start)
      | None -> fail (label ^ ": unterminated sidebar"))

(* Whether the category whose summary names [name] is rendered open. A category
   label is the text of a span inside its summary, so the nearest preceding
   <details> tag belongs to that category. *)
let category_open (sidebar : string) (name : string) (label : string) : bool =
  match find_from sidebar (">" ^ name ^ "</span>") 0 with
  | None -> fail (label ^ ": no collapsible category named " ^ name ^ "\n" ^ sidebar)
  | Some at ->
      let rec last_details from found =
        match find_from sidebar "<details" from with
        | Some i when i < at -> last_details (i + 1) (Some i)
        | Some _ | None -> found
      in
      begin match last_details 0 None with
      | None -> fail (label ^ ": category " ^ name ^ " is not inside <details>")
      | Some i ->
          let close = Option.get (find_from sidebar ">" i) in
          let tag = String.sub sidebar i (close - i) in
          count_occurrences tag " open" > 0
      end

let test_nested_sidebar () =
  let tokens_json = In_channel.with_open_bin "../design/tokens.json" In_channel.input_all in
  let doc rel_path raw_markdown : Site_builder.source_file =
    { collection = ""; rel_path; raw_markdown }
  in
  let docs_sources =
    [
      doc "index.md" "---\nlayout: home\nhero:\n  name: \"Docs\"\n---\n";
      doc "contents/intro.md" "---\ntitle: 소개\norder: 1\n---\n\n# 소개\n";
      doc "contents/guide/index.md" "---\ntitle: 가이드\norder: 2\n---\n\n# 가이드\n";
      doc "contents/guide/install.md" "---\ntitle: 설치\norder: 1\n---\n\n# 설치\n";
      doc "contents/guide/advanced/tuning.md" "---\ntitle: 튜닝\n---\n\n# 튜닝\n";
      doc "contents/solo/index.md" "---\ntitle: 단독\norder: 3\n---\n\n# 단독\n";
      doc "contents/xss/index.md"
        "---\ntitle: \"<img src=x onerror=alert(1)>\"\norder: 4\n---\n\n본문\n";
      doc "contents/xss/child.md" "---\ntitle: 자식\n---\n\n# 자식\n";
    ]
  in
  let page plan path =
    match List.find_opt (fun (a : Site_builder.output_artifact) -> a.out_path = path)
            plan.Site_builder.artifacts with
    | Some a -> a.content
    | None -> fail ("10 missing page " ^ path)
  in
  (* 10.1 A zero-configuration docs site builds its sidebar from directories. *)
  begin match Site_builder.compile_site ~config:default_docs_config ~tokens_json docs_sources with
  | Error e -> fail ("10.1 compile: " ^ error_to_string e)
  | Ok plan ->
      let tuning = sidebar_of (page plan "contents/guide/advanced/tuning/index.html") "10.1" in
      assert_not_contains tuning "기본 가이드" "10.1 default config has no fixed sidebar links";
      assert_true (category_open tuning "가이드" "10.1") "10.1 the active page's category is open";
      assert_true (category_open tuning "advanced" "10.1")
        "10.1 a directory without index.md is a category named after it";
      assert_contains tuning "href=\"/contents/guide\""
        "10.1 a directory index.md is its category link";
      assert_contains tuning "href=\"/contents/guide/advanced/tuning\" class=\"jt-sidebar-link active\""
        "10.1 the nested page is marked current";
      let intro = sidebar_of (page plan "contents/intro/index.html") "10.2" in
      assert_true (not (category_open intro "가이드" "10.2"))
        "10.2 categories off the active path start closed";
      assert_contains intro "href=\"/contents/solo\""
        "10.3 a directory holding only index.md stays reachable";
      assert_not_contains intro ">단독</span>"
        "10.3 a directory holding only index.md is a link, not a category";
      assert_not_contains intro "<img src=x" "10.4 a hostile category title is escaped";
      assert_contains intro "&lt;img src=x" "10.4 the escaped title is still shown";
      assert_contains (page plan "contents/intro/index.html") ".jt-sidebar-details:not([open])"
        "10.5 critical CSS keeps the closed-category rule when every category is closed";
      let install = page plan "contents/guide/install/index.html" in
      assert_contains install "href=\"/contents/guide\" class=\"jt-pager-link prev\""
        "10.6 pager goes depth-first: the category page precedes its first child";
      assert_contains install "href=\"/contents/guide/advanced/tuning\" class=\"jt-pager-link next\""
        "10.6 pager descends into nested categories"
  end;
  (* 10.7 Unified mode renders the same nested tree for documentation pages. *)
  let unified_sources =
    List.map (fun (s : Site_builder.source_file) -> { s with collection = "contents" })
      (List.tl docs_sources)
  in
  begin match
    Site_builder.compile_site ~config:{ default_blog_config with mode = Unified_mode }
      ~tokens_json unified_sources
  with
  | Error e -> fail ("10.7 compile: " ^ error_to_string e)
  | Ok plan ->
      let tuning = sidebar_of (page plan "contents/guide/advanced/tuning/index.html") "10.7" in
      assert_true (category_open tuning "advanced" "10.7") "10.7 unified docs nest by directory"
  end;
  (* 10.8 subux.json nests categories, embeds directory slices and rejects
     malformed entries instead of dropping them. *)
  let cli = Unix.realpath Sys.argv.(1) in
  let tokens = Unix.realpath "../design/tokens.json" in
  let root = Filename.temp_file "subux-sidebar-" "" in
  Sys.remove root;
  Unix.mkdir root 0o700;
  let path rel = Filename.concat root rel in
  let rec mkdir_p dir =
    if not (Sys.file_exists dir) then (mkdir_p (Filename.dirname dir); Unix.mkdir dir 0o755)
  in
  let write rel content =
    mkdir_p (Filename.dirname (path rel));
    Out_channel.with_open_bin (path rel) (fun ch -> Out_channel.output_string ch content)
  in
  let read rel = In_channel.with_open_bin (path rel) In_channel.input_all in
  let rec remove p =
    match (Unix.lstat p).Unix.st_kind with
    | Unix.S_DIR -> Array.iter (fun n -> remove (Filename.concat p n)) (Sys.readdir p); Unix.rmdir p
    | _ -> Unix.unlink p
  in
  Fun.protect ~finally:(fun () -> remove root) (fun () ->
    let build ?(cmd = "build") ~expect label =
      let status, log = run_cli_bounded cli ~log:(path "output.log")
          [ cmd; "-i"; path "site"; "-o"; path "out"; "--mode"; "docs"; "--tokens"; tokens ] in
      assert_true (status = Some (Unix.WEXITED expect)) (label ^ "\n" ^ log);
      log
    in
    List.iter (fun (rel, body) -> write ("site/" ^ rel) body)
      [ ("index.md", "---\nlayout: home\n---\n");
        ("contents/guide/index.md", "---\ntitle: Basics\n---\n\n# Basics\n");
        ("contents/guide/install.md", "---\ntitle: Install\n---\n\n# Install\n");
        ("contents/guide/deep/x.md", "---\ntitle: Deep\n---\n\n# Deep\n");
        ("contents/ref.md", "---\ntitle: Ref\n---\n\n# Ref\n");
        ("contents/api/a.md", "---\ntitle: Alpha\n---\n\n# Alpha\n");
        ("contents/api/b/c.md", "---\ntitle: Gamma\n---\n\n# Gamma\n");
        ("contents/extra.md", "---\ntitle: Extra\n---\n\n# Extra\n") ];
    let config json = write "site/subux.json" json in
    config {|{"baseUrl":"https://example.com","autoSidebar":true,"sidebar":[
      {"text":"Guide","items":[
        {"text":"Basics","link":"/contents/guide","items":[
          {"text":"Install","link":"/contents/guide/install"},
          {"text":"Evil leaf","link":"javascript:alert(1)"},
          {"text":"Evil category","link":"javascript:alert(2)","items":[
            {"text":"Deep","link":"/contents/guide/deep/x"}]}]},
        {"text":"Open by config","collapsed":false,"items":[
          {"text":"Ref","link":"/contents/ref"}]}]},
      {"text":"API","items":[{"autogenerated":"api"}]}]}|};
    ignore (build ~expect:0 "10.8 nested subux.json sidebar builds");
    let install = sidebar_of (read "out/contents/guide/install/index.html") "10.8" in
    assert_true (category_open install "Basics" "10.8") "10.8 an ancestor category is open";
    assert_true (category_open install "Open by config" "10.8") "10.8 collapsed:false opens a category";
    assert_true (not (category_open install "Evil category" "10.8"))
      "10.8 categories default to closed below the top level";
    assert_not_contains install "javascript:" "10.9 nested and category links pass Safe_url";
    assert_true (count_occurrences install "href=\"/contents/guide/install\"" = 1)
      "10.10 a page placed in a nested category is not repeated by autoSidebar";
    assert_contains install "href=\"/contents/api/a\"" "10.11 autogenerated expands a directory";
    assert_true (not (category_open install "b" "10.11"))
      "10.11 autogenerated keeps subdirectories as closed categories";
    assert_true (count_occurrences install "href=\"/contents/api/b/c\"" = 1)
      "10.11 autogenerated pages are not repeated by autoSidebar";
    assert_contains install "href=\"/contents/extra\"" "10.12 autoSidebar appends unplaced pages";
    let ref_page = read "out/contents/ref/index.html" in
    assert_contains ref_page "href=\"/contents/guide/deep/x\" class=\"jt-pager-link prev\""
      "10.13 pager walks configured categories depth-first";
    assert_contains ref_page "href=\"/contents/api/a\" class=\"jt-pager-link next\""
      "10.13 pager continues into an autogenerated slice";
    List.iter (fun (json, expected, label) ->
        config json;
        assert_contains (build ~cmd:"check" ~expect:1 label)
          ("Configuration error: " ^ expected) (label ^ " names the entry"))
      [ ({|{"sidebar":[{"text":"x","collapsed":"yes","items":[]}]}|},
         "sidebar[0].collapsed must be true or false", "10.14 non-boolean collapsed");
        ({|{"sidebar":[{"text":"x","items":[{"link":"/a"}]}]}|},
         "sidebar[0].items[0] needs a non-empty text", "10.14 entry without text");
        ({|{"sidebar":[{"text":"x","items":"nope"}]}|},
         "sidebar[0].items must be an array", "10.14 items that are not an array");
        ({|{"sidebar":[{"text":"x"}]}|},
         "sidebar[0] needs a link, items or both", "10.14 entry with neither link nor items");
        ({|{"sidebar":[{"autogenerated":"../outside"}]}|},
         "sidebar[0] autogenerated must be a relative directory", "10.14 autogenerated outside the docs");
        ({|{"sidebar":[{"autogenerated":"/"}]}|},
         "sidebar[0] autogenerated must be a relative directory", "10.14 absolute autogenerated");
        ({|{"sidebar":[{"autogenerated":""}]}|},
         "sidebar[0] autogenerated must be a relative directory", "10.14 empty autogenerated");
        ({|{"sidebar":[{"autogenerated":"..\\outside"}]}|},
         "sidebar[0] autogenerated must be a relative directory", "10.14 backslash autogenerated");
        ({|{"sidebar":[{"autogenerated":"C:/outside"}]}|},
         "sidebar[0] autogenerated must be a relative directory", "10.14 drive-letter autogenerated");
        ({|{"sidebar":[{"text":"x","link":"/a","colapsed":true}]}|},
         "sidebar[0] accepts only text, link, items and collapsed", "10.14 misspelled key");
        ({|{"sidebar":[{"text":"x","link":"/a","collapsed":false}]}|},
         "sidebar[0] collapsed applies only to an entry with items", "10.14 collapsed on a link");
        ({|{"sidebar":null}|}, "sidebar must be an array", "10.14 sidebar that is not an array") ]);
  (* 10.15 A slice never repeats a page the configuration already links, such
     as its category's own index, so the pager cannot point at itself. *)
  let sdoc ?order slug title : Sidebar.doc = { slug = Slug.of_string slug; title; order } in
  let docs =
    [ sdoc "contents/guide" "Guide"; sdoc "contents/guide/install" "Install";
      sdoc "contents/solo" "Solo" ]
  in
  let links items = List.map snd (Sidebar.reading_order items) in
  let category ?(items = []) link =
    Sidebar_category { text = "Guide"; link = Some link; collapsed = None; items }
  in
  assert_eq_str
    (String.concat " " (links (Sidebar.resolve ~auto:true docs
       ~configured:[ category "/contents/guide" ~items:[ Sidebar_autogenerated [ "guide" ] ] ])))
    "/contents/guide /contents/guide/install /contents/solo"
    "10.15 a slice skips the category's own page";
  assert_eq_str
    (String.concat " " (links (Sidebar.resolve ~auto:false docs
       ~configured:[ Sidebar_autogenerated []; Sidebar_autogenerated [ "guide" ] ])))
    "/contents/guide /contents/guide/install /contents/solo"
    "10.15 overlapping slices list each page once";
  (* 10.16 A fragment or query names the same page. *)
  assert_eq_str (Sidebar.normalize_href "/contents/guide/#install") "/contents/guide"
    "10.16 fragments are ignored when matching pages";
  assert_eq_str
    (String.concat " " (links (Sidebar.resolve ~auto:true docs
       ~configured:[ category "/contents/guide#top" ~items:[ Sidebar_link { text = "S"; link = "/contents/solo?x=1" } ] ])))
    "/contents/guide#top /contents/solo?x=1 /contents/guide/install"
    "10.16 autoSidebar does not re-add a page linked with a fragment or query";
  (* 10.17 Equal orders fall back to the title. *)
  assert_eq_str
    (String.concat " " (List.map fst (Sidebar.reading_order (Sidebar.resolve ~auto:true ~configured:[]
       [ sdoc ~order:1 "contents/a" "Zulu"; sdoc ~order:1 "contents/a-b" "Alpha" ]))))
    "Alpha Zulu" "10.17 siblings with the same order sort by title";
  (* 10.18 Unified mode lists documentation pages only, not blog articles. *)
  begin match
    Site_builder.compile_site ~config:{ default_blog_config with mode = Unified_mode } ~tokens_json
      [ { collection = "contents"; rel_path = "contents/guide/start.md";
          raw_markdown = "---\ntitle: Start\n---\n\n# Start\n" };
        { collection = "articles"; rel_path = "articles/guide/news.md";
          raw_markdown = "---\ntitle: Unified News Article\ndate: 2026-01-01\n---\n\n본문\n" } ]
  with
  | Error e -> fail ("10.18 compile: " ^ error_to_string e)
  | Ok plan ->
      let start = sidebar_of (page plan "contents/guide/start/index.html") "10.18" in
      assert_contains start "href=\"/contents/guide/start\"" "10.18 docs stay in the sidebar";
      assert_not_contains start "Unified News Article" "10.18 blog articles stay out of the docs sidebar"
  end;
  (* 10.19 A page linked twice is never its own previous or next page. *)
  let twice =
    { default_docs_config with
      sidebar =
        [ Sidebar_category
            { text = "Guide"; link = Some "/contents/guide#intro"; collapsed = None;
              items =
                [ Sidebar_link { text = "Guide again"; link = "/contents/guide" };
                  Sidebar_link { text = "설치"; link = "/contents/guide/install" } ] } ] }
  in
  begin match Site_builder.compile_site ~config:twice ~tokens_json docs_sources with
  | Error e -> fail ("10.19 compile: " ^ error_to_string e)
  | Ok plan ->
      let guide = page plan "contents/guide/index.html" in
      assert_contains guide "href=\"/contents/guide/install\" class=\"jt-pager-link next\""
        "10.19 next skips a second link to the current page"
  end;
  (* 10.20 /index.html names the same page. *)
  assert_eq_str (Sidebar.normalize_href "/contents/guide/index.html") "/contents/guide"
    "10.20 a trailing index.html is ignored when matching pages";
  assert_eq_str
    (String.concat " " (links (Sidebar.resolve ~auto:false docs
       ~configured:[ Sidebar_link { text = "G"; link = "/contents/guide/index.html" };
                     Sidebar_autogenerated [] ])))
    (* Without its page the "guide" category takes the directory name, which
       sorts after "Solo". *)
    "/contents/guide/index.html /contents/solo /contents/guide/install"
    "10.20 a slice skips a page linked through index.html";
  (* 10.21 # in a file name is part of the page, not a fragment, so a C# page
     is still listed when only the C page is configured. *)
  let titles items = String.concat " | " (List.map fst (Sidebar.reading_order items)) in
  let c_sharp =
    Sidebar.resolve ~auto:true
      ~configured:[ Sidebar_link { text = "C"; link = "/contents/C" } ]
      [ sdoc "contents/C" "C"; sdoc "contents/C#" "C sharp" ]
  in
  assert_eq_str (titles c_sharp) "C | C sharp" "10.21 a C# page is not mistaken for the C page";
  assert_eq_str (String.concat " " (List.map snd (Sidebar.reading_order c_sharp)))
    "/contents/C /contents/C%23" "10.21 the C# page links to itself, not to the C page";
  (* 10.22 A page listed in two separate places is visited once. *)
  let spread =
    { default_docs_config with
      sidebar =
        [ Sidebar_link { text = "Intro"; link = "/contents/intro/index.html" };
          Sidebar_link { text = "Solo"; link = "/contents/solo" };
          Sidebar_link { text = "Intro again"; link = "/contents/intro" };
          Sidebar_link { text = "설치"; link = "/contents/guide/install" } ];
      auto_sidebar = false }
  in
  begin match Site_builder.compile_site ~config:spread ~tokens_json docs_sources with
  | Error e -> fail ("10.22 compile: " ^ error_to_string e)
  | Ok plan ->
      assert_contains (page plan "contents/solo/index.html")
        "href=\"/contents/guide/install\" class=\"jt-pager-link next\""
        "10.22 next moves past a page already visited instead of going back"
  end;
  (* 10.23 A file named index.html.md is its own page, not its parent. *)
  assert_eq_str
    (titles (Sidebar.resolve ~auto:true
       ~configured:[ Sidebar_link { text = "Ref"; link = "/contents/ref/index.html/" } ]
       [ sdoc "contents/ref/index.html" "Ref page" ]))
    "Ref" "10.23 autoSidebar does not re-add a configured index.html.md page";
  (* 10.24 A colon inside a relative directory name is allowed. *)
  begin match Json_parser.parse {|[{"autogenerated":"api/v1:legacy"}]|} with
  | Ok json -> (
      match Sidebar.of_json json with
      | Ok [ Sidebar_autogenerated [ "api"; "v1:legacy" ] ] -> ()
      | Ok _ -> fail "10.24 unexpected sidebar"
      | Error e -> fail ("10.24 a colon in a directory name is valid: " ^ error_to_string e))
  | Error e -> fail ("10.24 parse: " ^ error_to_string e)
  end;
  (* 10.25 A file name holding URL delimiters is written to disk as is, and
     every href to it escapes them, so the link opens that page. *)
  let delimiters =
    [ doc "index.md" "---\nlayout: home\n---\n";
      doc "contents/C.md" "---\ntitle: C\norder: 1\n---\n\n# C\n";
      doc "contents/C#.md" "---\ntitle: C sharp\norder: 2\n---\n\n# C#\n";
      doc "contents/a?b.md" "---\ntitle: Query\norder: 3\n---\n\n# Q\n";
      doc "contents/100%.md" "---\ntitle: Percent\norder: 4\n---\n\n# P\n";
      doc "contents/my page.md" "---\ntitle: Space\norder: 5\n---\n\n# S\n";
      doc "contents/설치.md" "---\ntitle: 설치\norder: 6\n---\n\n# 설치\n" ]
  in
  begin match Site_builder.compile_site ~config:default_docs_config ~tokens_json delimiters with
  | Error e -> fail ("10.25 compile: " ^ error_to_string e)
  | Ok plan ->
      let sharp = page plan "contents/C#/index.html" in
      List.iter
        (fun (href, label) -> assert_contains sharp ("href=\"" ^ href ^ "\"") ("10.25 " ^ label))
        [ ("/contents/C%23", "# is escaped");
          ("/contents/a%3Fb", "? is escaped");
          ("/contents/100%25", "% is escaped");
          ("/contents/my%20page", "a space is escaped");
          ("/contents/설치", "non-ASCII text stays readable") ];
      assert_contains sharp "href=\"/contents/C%23\" class=\"jt-sidebar-link active\""
        "10.25 the escaped page is still marked current";
      assert_not_contains (page plan "contents/C/index.html")
        "href=\"/contents/C%23\" class=\"jt-sidebar-link active\""
        "10.25 the C page does not claim the C# page";
      assert_contains (page plan "contents/C/index.html")
        "href=\"/contents/C%23\" class=\"jt-pager-link next\""
        "10.25 the pager links to the escaped page"
  end;
  (* 10.26 A configured link names a page whether or not it is percent-encoded,
     so autoSidebar does not list that page a second time. *)
  assert_eq_str
    (titles (Sidebar.resolve ~auto:true
       ~configured:
         [ Sidebar_link { text = "Space"; link = "/contents/my page" };
           Sidebar_link { text = "Sharp"; link = "/contents/C%23" };
           Sidebar_link { text = "Install"; link = "/contents/%EC%84%A4%EC%B9%98" };
           Sidebar_link { text = "Lower"; link = "/contents/a%3fb" } ]
       [ sdoc "contents/my page" "Space page"; sdoc "contents/C#" "C sharp";
         sdoc "contents/설치" "설치"; sdoc "contents/a?b" "Query" ]))
    "Space | Sharp | Install | Lower" "10.26 raw and encoded links name the same page";
  print_endline "PASS: Nested sidebar tests"

let () =
  test_frontmatter ();
  test_markdown_rendering ();
  test_safe_urls ();
  test_color_tokens_and_site_builder ();
  test_adapters ();
  test_public_files ();
  test_head_links ();
  test_site_options ();
  test_cli_assets ();
  test_cli_bundled_tokens ();
  test_cli_public_dir ();
  test_cli_discovery_links ();
  test_nested_sidebar ();

  test_lighthouse_tasks ();
  if Array.length Sys.argv <> 3 then fail "Expected CLI executable and tokens path";
  Cloudflare_cli.run ~executable:Sys.argv.(1) ~tokens_path:Sys.argv.(2);
  print_endline "\nALL TESTS PASSED!"
