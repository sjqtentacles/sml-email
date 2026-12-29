structure Tests = struct open Harness structure E = Email
fun run () = let
  (* Hand-written MIME string — exercises the real parse path *)
  val mime =
    "Content-Type: multipart/mixed; boundary=sep\n\
    \\n\
    \--sep\n\
    \Content-Type: text/plain\n\
    \\n\
    \hello world\n\
    \--sep\n\
    \Content-Type: text/html\n\
    \\n\
    \<b>hi</b>\n\
    \--sep--\n"

  val () = section "MIME parse from string"
  val msg = E.parseMultipart mime
  val () = checkInt    "2 parts"       (2, List.length (#parts msg))
  val () = checkString "part0 ctype"   ("text/plain", #ctype (List.nth (#parts msg, 0)))
  val () = checkString "part1 ctype"   ("text/html",  #ctype (List.nth (#parts msg, 1)))
  val () = checkBool   "part0 body ok" (true, String.isSubstring "hello" (#body (List.nth (#parts msg, 0))))

  (* Round-trip: serialize then re-parse *)
  val () = section "MIME round-trip"
  val s    = E.serialize msg
  val msg2 = E.parseMultipart s
  val () = checkInt "parts preserved" (List.length (#parts msg), List.length (#parts msg2))

  fun parse ct body = E.parseMultipart ("Content-Type: " ^ ct ^ "\n\n" ^ body)
  fun bodies (m : E.message) = List.map #body (#parts m)
  fun ctypes (m : E.message) = List.map #ctype (#parts m)
  fun headerLines hs = List.map (fn (n, v) => n ^ "=" ^ v) hs
  fun topLines (m : E.message) = headerLines (#headers m)
  fun partLines (m : E.fullMessage) = List.map (headerLines o #headers) (#parts m)

  val () = section "folded headers"
  val () = checkStringList "boundary on a continuation line" (["x"],
             bodies (parse "multipart/mixed;\n boundary=sep" "--sep\n\nx\n--sep--\n"))
  val () = checkStringList "continuation with a colon" (["Subject=a b: c", "To=d"],
             topLines (E.parseMultipart "Subject: a\r\n b: c\r\nTo: d\r\n\r\n"))
  val () = checkStringList "tab, several lines, empty first line" (["A=1\t2 3", "B=4"],
             topLines (E.parseMultipart "A: 1\n\t2\n 3\nB:\n 4\n\n"))
  val () = checkStringList "continuation of nothing or of a bad line is dropped" (["A=1"],
             topLines (E.parseMultipart " x: y\nA: 1\nbad\n z: 2\n\n"))
  val () = checkStringList "folded part header" (["text/plain; charset=utf-8"],
             ctypes (parse "multipart/mixed; boundary=sep"
                       "--sep\nContent-Type: text/plain;\n charset=utf-8\n\nx\n--sep--\n"))

  val () = section "boundary parameter"
  fun withBoundary param b = bodies (parse ("multipart/mixed" ^ param)
                                       ("--" ^ b ^ "\n\nx\n--" ^ b ^ "--\n"))
  val () = checkStringList "quoted with a space" (["x"], withBoundary "; boundary=\"a b\"" "a b")
  val () = checkStringList "quoted with a semicolon" (["x"], withBoundary "; boundary=\"a;b\"" "a;b")
  val () = checkStringList "quoted with an escape" (["x"], withBoundary "; boundary=\"a\\b\"" "ab")
  val () = checkStringList "quoted with a trailing space" (["x"], withBoundary "; boundary=\"sep \"" "sep")
  val () = checkStringList "upper-case name" (["x"], withBoundary "; BOUNDARY=sep" "sep")
  val () = checkStringList "spaces around it" (["x"], withBoundary " ;  boundary=sep ; a=b" "sep")
  val () = checkStringList "unquoted with '='" (["x"], withBoundary ";boundary=--=_P" "--=_P")
  val () = checkStringList "not the text of another parameter" (["x"],
             withBoundary "; name=\"x;boundary=evil\"; boundary=good" "good")
  val () = checkStringList "unterminated quote" (["x"], withBoundary "; boundary=\"sep" "sep")

  val () = section "delimiter lines"
  fun sepBodies s = bodies (parse "multipart/mixed; boundary=sep" s)
  val () = checkStringList "trailing spaces and tabs" (["x", "y"],
             sepBodies "--sep \n\nx\n--sep\t \n\ny\n--sep-- \nepilogue\n--sep\n\nz\n")
  val () = checkStringList "longer boundary is not a delimiter" (["x\n--sepa\n--sep-\ny"],
             sepBodies "--sep\n\nx\n--sepa\n--sep-\ny\n--sep--\n")
  val () = checkStringList "empty and header-only parts" (["", "", ""],
             sepBodies "--sep\n\n--sep\n\n\n--sep\nA: b\n--sep--\n")
  val () = checkStringList "unterminated part runs to the end" (["x\n"], sepBodies "--sep\n\nx\n")
  val () = checkInt "closing delimiter only" (0, List.length (sepBodies "--sep--\n"))

  val () = section "bodies are exact"
  fun crlfMsg body = "Content-Type: multipart/mixed; boundary=sep\r\n\r\n--sep\r\n\r\n"
                     ^ body ^ "\r\n--sep--\r\n"
  fun crlfBodies body = bodies (E.parseMultipart (crlfMsg body))
  val () = checkStringList "CRLF inside" (["A\r\nB"], crlfBodies "A\r\nB")
  val () = checkStringList "lone CR and LF" (["\rA\nB\r"], crlfBodies "\rA\nB\r")
  val () = checkStringList "trailing blank lines" (["A\r\n\r\n"], crlfBodies "A\r\n\r\n")

  val () = section "serialize keeps the message"
  val full = E.parseFull
    "Subject: x\n\
    \Content-Type: Multipart/Related; type=\"text/html\"; boundary=sep; start=a\n\
    \To: y\n\
    \\n\
    \--sep\n\
    \Content-ID: <1>\n\
    \Content-Type: application/pdf\n\
    \Content-Transfer-Encoding: base64\n\
    \\n\
    \JVBERi0=\n\
    \--sep--\n"
  val () = checkStringList "part headers other than Content-Type"
             (["Content-ID=<1>", "Content-Transfer-Encoding=base64"], List.hd (partLines full))
  val () = checkString "serialized"
    ("Subject: x\n\
     \Content-Type: Multipart/Related; type=\"text/html\"; start=a; boundary=simple\n\
     \To: y\n\
     \\n\
     \--simple\n\
     \Content-Type: application/pdf\n\
     \Content-ID: <1>\n\
     \Content-Transfer-Encoding: base64\n\
     \\n\
     \JVBERi0=\n\
     \--simple--\n", E.serializeFull full)
  val () = checkStringList "parseFull inverts serializeFull"
             (List.hd (partLines full), List.hd (partLines (E.parseFull (E.serializeFull full))))
  val simple = E.parseMultipart (E.serializeFull full)
  val () = checkStringList "parseMultipart gives the same ctypes and bodies"
             (["application/pdf", "JVBERi0="], ctypes simple @ bodies simple)
  val () = checkStringList "serialize keeps the message headers"
             (["Subject=x", "Content-Type=Multipart/Related; type=\"text/html\"; start=a; boundary=simple", "To=y"],
              topLines (E.parseMultipart (E.serialize simple)))
  fun part b : E.part = { ctype = "text/plain", body = b }
  fun again bs = bodies (E.parseMultipart (E.serialize { headers = [], parts = List.map part bs }))
  fun roundTrips name bs = checkStringList name (bs, again bs)
  val () = roundTrips "body with a --simple line" ["a\n--simple\nb"]
  val () = roundTrips "body starting with --simple" ["--simple", "x"]
  val () = roundTrips "bodies with --simple and --simple1" ["a\n--simple--", "b\n--simple1\n"]
  val () = roundTrips "empty bodies" ["", "\n", ""]
  val () = roundTrips "CRLF, lone CR and trailing CR" ["a\r\nb", "c\rd", "e\r"]
  val () = checkStringList "non-multipart type becomes multipart/mixed"
             (["Content-Type=multipart/mixed; boundary=simple", "A=b"],
              topLines (E.parseMultipart (E.serialize
                { headers = [("Content-Type", "text/plain"), ("A", "b")], parts = [part "x"] })))

  val () = section "serialize cannot be made to inject headers"
  val evilFull = E.parseFull (E.serializeFull
    { headers = [("A\nX-Evil", "1\r\nX-Evil: 2")],
      parts = [{ headers = [("B", "1\nX-Evil: 3")], ctype = "text/plain\nX-Evil: 1", body = "b" }] })
  val evil = E.parseMultipart (E.serialize
    { headers = [("A\nX-Evil", "1\r\nX-Evil: 2")],
      parts = [{ ctype = "text/plain\nX-Evil: 1", body = "b" }] })
  val () = checkStringList "message headers"
             (["AX-Evil=1X-Evil: 2", "Content-Type=multipart/mixed; boundary=simple"], topLines evil)
  val () = checkStringList "part headers" (["B=1X-Evil: 3"], List.hd (partLines evilFull))
  val () = checkStringList "serializeFull: message headers and ctype"
             (topLines evil @ ctypes evil,
              headerLines (#headers evilFull) @ List.map #ctype (#parts evilFull))
  val () = checkStringList "ctype" (["text/plainX-Evil: 1"], ctypes evil)
  val () = checkStringList "body" (["b"], bodies evil)
in Harness.run () end end
