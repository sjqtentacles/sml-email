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
in Harness.run () end end
