structure Email :> EMAIL =
struct
  type part    = { ctype : string, body : string }
  type message = { headers : (string * string) list, parts : part list }

  type fullPart    = { headers : (string * string) list, ctype : string, body : string }
  type fullMessage = { headers : (string * string) list, parts : fullPart list }

  fun isWsp c = c = #" " orelse c = #"\t"

  fun slice (s, i, j) = String.substring (s, i, j - i)

  (* First index in [i, size s) whose character fails p, else size s. *)
  fun skip p s i =
    if i < String.size s andalso p (String.sub (s, i)) then skip p s (i + 1) else i

  (* The line starting at i: (end of its text, start of the next line). The
     text excludes the LF or CRLF. *)
  fun lineAt s i =
    let
      val e = skip (fn c => c <> #"\n") s i
      val stop = if e > i andalso String.sub (s, e - 1) = #"\r" then e - 1 else e
    in (stop, Int.min (e + 1, String.size s)) end

  (* Parse the header lines of s in [i, limit), up to a blank line. A line
     starting with a space or tab continues the previous one (RFC 5322
     2.2.3); lines with no colon are ignored, with their continuations.
     Returns (headers, start of the body). *)
  fun parseHeaders s (i, limit) =
    let
      fun value chunks =
        Substring.string
          (Substring.dropl Char.isSpace (Substring.full (String.concat (List.rev chunks))))
      fun finish acc =
        List.rev (List.mapPartial (Option.map (fn (n, chunks) => (n, value chunks))) acc)
      fun loop i acc =
        if i >= limit then (finish acc, limit)
        else
          let val (stop, next) = lineAt s i
          in
            if stop = i then (finish acc, next)
            else if isWsp (String.sub (s, i)) then
              loop next
                (case acc of
                   SOME (n, chunks) :: rest => SOME (n, slice (s, i, stop) :: chunks) :: rest
                 | _ => acc)
            else
              let val colon = skip (fn c => c <> #":" andalso c <> #"\n") s i
              in
                if colon >= stop then loop next (NONE :: acc)
                else loop next (SOME (slice (s, i, colon), [slice (s, colon + 1, stop)]) :: acc)
              end
          end
    in loop i [] end

  fun isContentType (name, _) = String.map Char.toLower name = "content-type"

  (* ---- Content-Type parameters (RFC 2045 5.1) ---- *)

  (* Contents of a quoted-string whose opening quote is just before i, and the
     index after its closing quote. *)
  fun quoted s i =
    let
      val n = String.size s
      fun loop i acc =
        if i >= n then (String.implode (List.rev acc), n)
        else
          case String.sub (s, i) of
            #"\"" => (String.implode (List.rev acc), i + 1)
          | #"\\" => if i + 1 < n then loop (i + 2) (String.sub (s, i + 1) :: acc)
                     else loop n acc
          | c => loop (i + 1) (c :: acc)
    in loop i [] end

  (* Index of the first ';' at or after i that is outside quotes. *)
  fun semicolon s i =
    let val j = skip (fn c => c <> #";" andalso c <> #"\"") s i
    in
      if j < String.size s andalso String.sub (s, j) = #"\""
      then semicolon s (#2 (quoted s (j + 1)))
      else j
    end

  (* "multipart/mixed; boundary=sep" -> ("multipart/mixed", [("boundary","sep")]).
     Parameter names are lower-cased. *)
  fun parseContentType s =
    let
      val n = String.size s
      fun trimr t = Substring.string (Substring.dropr Char.isSpace (Substring.full t))
      fun loop i acc =                     (* i is at a ';' or at the end *)
        if i >= n then List.rev acc
        else
          let
            val i = skip Char.isSpace s (i + 1)
            val j = skip (fn c => c <> #"=" andalso c <> #";") s i
          in
            if j >= n orelse String.sub (s, j) = #";" then loop j acc
            else
              let
                val name = String.map Char.toLower (trimr (slice (s, i, j)))
                val k = skip Char.isSpace s (j + 1)
                val (value, e) =
                  if k < n andalso String.sub (s, k) = #"\"" then quoted s (k + 1)
                  else
                    let val e = skip (fn c => c <> #";" andalso not (Char.isSpace c)) s k
                    in (slice (s, k, e), e) end
              in loop (semicolon s e) ((name, value) :: acc) end
          end
      val i = semicolon s 0
    in (trimr (slice (s, 0, i)), loop i []) end

  fun isBoundary (name, _) = name = "boundary"

  (* ---- parsing ---- *)

  fun parseFull s : fullMessage =
    let
      val n = String.size s
      val (topHeaders, bodyStart) = parseHeaders s (0, n)

      fun parseParts boundary =
        let
          val delim = "--" ^ boundary
          val m = String.size delim

          (* Is the line [i, stop) a delimiter? SOME true for the closing one.
             Trailing spaces and tabs are transport padding (RFC 2046 5.1.1). *)
          fun delimiter (i, stop) =
            if stop - i < m orelse slice (s, i, i + m) <> delim then NONE
            else
              case Substring.string
                     (Substring.dropr isWsp (Substring.full (slice (s, i + m, stop)))) of
                "" => SOME false
              | "--" => SOME true
              | _ => NONE

          (* Next delimiter line at or after i: (its start, closing?, next line) *)
          fun findDelim i =
            if i >= n then NONE
            else
              let val (stop, next) = lineAt s i
              in
                case delimiter (i, stop) of
                  SOME closing => SOME (i, closing, next)
                | NONE => findDelim next
              end

          (* The line break before a delimiter at d belongs to the delimiter. *)
          fun beforeBreak d =
            if d >= 2 andalso String.sub (s, d - 2) = #"\r" then d - 2 else d - 1

          fun parsePart (i, limit, bodyEnd) =
            let
              val (headers, b) = parseHeaders s (i, limit)
              val ctype =
                case List.find isContentType headers of SOME (_, v) => v | NONE => "text/plain"
            in
              { headers = List.filter (not o isContentType) headers,
                ctype = ctype,
                body = if b >= bodyEnd then "" else slice (s, b, bodyEnd) }
            end

          fun loop i acc =                 (* i is just after a delimiter line *)
            case findDelim i of
              NONE => List.rev (parsePart (i, n, n) :: acc)
            | SOME (d, closing, next) =>
                let val acc = parsePart (i, d, beforeBreak d) :: acc
                in if closing then List.rev acc else loop next acc end
        in
          case findDelim bodyStart of
            SOME (_, false, next) => loop next []
          | _ => []
        end

      val parts =
        case List.find isContentType topHeaders of
          NONE => []
        | SOME (_, ct) =>
            (case List.find isBoundary (#2 (parseContentType ct)) of
               NONE => []
             | SOME (_, boundary) =>
                 (* a boundary cannot end in a space (RFC 2046 5.1.1) *)
                 parseParts (Substring.string (Substring.dropr isWsp (Substring.full boundary))))
    in
      { headers = topHeaders, parts = parts }
    end

  fun parseMultipart s : message =
    let val { headers, parts } = parseFull s
    in
      { headers = headers,
        parts = List.map (fn { ctype, body, ... } => { ctype = ctype, body = body }) parts }
    end

  (* ---- serialising ---- *)

  (* A CR or LF in a header would start a new header line. *)
  val noBreaks = String.translate (fn #"\r" => "" | #"\n" => "" | c => String.str c)

  (* A parameter value as a token if it can be one, else a quoted-string. *)
  fun quoteValue v =
    let
      fun tokenChar c = Char.isGraph c andalso not (Char.contains "()<>@,;:\\\"/[]?=" c)
      fun esc c = if c = #"\"" orelse c = #"\\" then "\\" ^ String.str c else String.str c
    in
      if v <> "" andalso List.all tokenChar (String.explode v) then v
      else "\"" ^ String.translate esc v ^ "\""
    end

  fun serializeFull ({ headers, parts } : fullMessage) =
    let
      (* CRLF if a body has a CR, so that one ending in CR is not misread. *)
      val nl =
        if List.exists (fn { body, ... } => Char.contains body #"\r") parts then "\r\n" else "\n"
      fun header (name, value) =
        Substring.string (Substring.dropl Char.isSpace (Substring.full (noBreaks name)))
        ^ ": " ^ noBreaks value ^ nl
      fun partText { headers, ctype, body } =
        header ("Content-Type", ctype)
        ^ String.concat (List.map header (List.filter (not o isContentType) headers))
        ^ nl ^ body
      val texts = List.map partText parts

      (* No line of a part may start with "--" ^ boundary. *)
      fun clashes bnd =
        let val d = "--" ^ bnd
        in List.exists (fn t => String.isPrefix d t orelse String.isSubstring ("\n" ^ d) t) texts
        end
      fun pick k =
        let val bnd = "simple" ^ Int.toString k in if clashes bnd then pick (k + 1) else bnd end
      val bnd = if clashes "simple" then pick 1 else "simple"

      fun multipart ct =
        let
          val (mediaType, params) = parseContentType ct
          val (mediaType, params) =
            if String.isPrefix "multipart/" (String.map Char.toLower mediaType)
            then (mediaType, List.filter (not o isBoundary) params)
            else ("multipart/mixed", [])
        in
          mediaType
          ^ String.concat (List.map (fn (k, v) => "; " ^ k ^ "=" ^ quoteValue v) params)
          ^ "; boundary=" ^ bnd
        end
      (* Rewrite the first Content-Type in place, drop any others, and add one
         at the end if there is none. *)
      fun top ([], seen) = if seen then [] else [("Content-Type", multipart "")]
        | top ((h as (name, v)) :: rest, seen) =
            if not (isContentType h) then h :: top (rest, seen)
            else if seen then top (rest, seen)
            else (name, multipart v) :: top (rest, true)
    in
      String.concat (List.map header (top (headers, false)))
      ^ nl
      ^ String.concat (List.map (fn t => "--" ^ bnd ^ nl ^ t ^ nl) texts)
      ^ "--" ^ bnd ^ "--" ^ nl
    end

  fun serialize ({ headers, parts } : message) =
    serializeFull
      { headers = headers,
        parts = List.map (fn { ctype, body } => { headers = [], ctype = ctype, body = body }) parts }
end
