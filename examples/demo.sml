(* demo.sml - parse a raw MIME multipart/mixed message into typed headers and
   parts, inspect it, serialize it back, and re-parse the round trip.
   Deterministic: identical output on every run and both compilers. *)

structure E = Email

val raw =
  String.concatWith "\n"
    [ "From: alice@example.com"
    , "To: bob@example.com"
    , "Subject: Weekly report"
    , "Content-Type: multipart/mixed; boundary=XYZ"
    , ""
    , "--XYZ"
    , "Content-Type: text/plain"
    , ""
    , "Hi Bob, the report is attached."
    , "--XYZ"
    , "Content-Type: text/html"
    , ""
    , "<p>Hi Bob, the report is attached.</p>"
    , "--XYZ--"
    , ""
    ]

val msg = E.parseMultipart raw

val () = print "Email demo\n"
val () = print "headers:\n"
val () = List.app (fn (k, v) => print ("  " ^ k ^ ": " ^ v ^ "\n")) (#headers msg)
val () = print ("parts: " ^ Int.toString (List.length (#parts msg)) ^ "\n")
val () = List.app (fn { ctype, body, ... } => print ("  [" ^ ctype ^ "] " ^ body ^ "\n")) (#parts msg)

val reserialized = E.serialize msg
val () = print "\nre-serialized message:\n"
val () = print reserialized

val msg2 = E.parseMultipart reserialized
val () = print ("\nround-trip part count = " ^ Int.toString (List.length (#parts msg2)) ^ "\n")
