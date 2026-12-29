signature EMAIL =
sig
  (* `ctype` is the part's Content-Type value ("text/plain" when it has none);
     `headers` holds every other header of the part, in order. `body` is the
     exact bytes of the part: line endings are not converted. *)
  type part = { headers : (string * string) list, ctype : string, body : string }
  type message = { headers : (string * string) list, parts : part list }

  (* Accepts CRLF and LF input. Folded headers are unfolded. *)
  val parseMultipart : string -> message

  (* Writes the message headers and all parts. A multipart Content-Type keeps
     its subtype and parameters, except that the boundary is replaced by one
     that occurs in no part; any other Content-Type becomes multipart/mixed.
     CR and LF are removed from header names and values. Lines end in LF, or
     in CRLF when some body contains a CR. *)
  val serialize : message -> string
end
