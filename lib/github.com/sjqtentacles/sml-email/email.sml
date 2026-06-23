structure Email :> EMAIL =
struct
  type part    = { ctype : string, body : string }
  type message = { headers : (string * string) list, parts : part list }

  (* Strip a single trailing '\r' if present *)
  fun stripCR s =
    let val n = String.size s
    in if n > 0 andalso String.sub (s, n - 1) = #"\r"
       then String.extract (s, 0, SOME (n - 1))
       else s
    end

  (* Split a string on '\n', stripping trailing '\r' from each line *)
  fun splitLines s =
    let
      fun loop [] cur acc = List.rev (stripCR (String.implode (List.rev cur)) :: acc)
        | loop (#"\n" :: rest) cur acc =
            loop rest [] (stripCR (String.implode (List.rev cur)) :: acc)
        | loop (c :: rest) cur acc = loop rest (c :: cur) acc
    in
      loop (String.explode s) [] []
    end

  (* Parse header lines until a blank line (or end of input).
     Returns (headers, remaining_lines). *)
  fun parseHeaders lines =
    let
      fun loop [] acc = (List.rev acc, [])
        | loop ("" :: rest) acc = (List.rev acc, rest)
        | loop (line :: rest) acc =
            (case Substring.splitl (fn c => c <> #":") (Substring.full line) of
               (name, colon_value) =>
                 if Substring.size colon_value = 0 then
                   loop rest acc
                 else
                   let
                     (* drop the leading colon, then trim leading spaces *)
                     val raw = Substring.triml 1 colon_value
                     val value = Substring.string (Substring.dropl Char.isSpace raw)
                   in
                     loop rest ((Substring.string name, value) :: acc)
                   end)
    in
      loop lines []
    end

  (* Find "boundary=XXX" in a Content-Type value such as
     "multipart/mixed; boundary=sep" or "multipart/mixed; boundary=\"sep\"" *)
  fun findBoundary ctypeVal =
    let
      val parts = String.tokens (fn c => c = #";") ctypeVal
      fun trim s = String.translate
        (fn c => if c = #" " orelse c = #"\t" orelse c = #"\"" then "" else String.str c) s
      fun find [] = NONE
        | find (p :: ps) =
            let val t = trim p
            in if String.isPrefix "boundary=" t
               then SOME (String.extract (t, 9, NONE))
               else find ps
            end
    in
      find parts
    end

  fun parseMultipart s =
    let
      val allLines = splitLines s

      val (topHeaders, bodyLines) = parseHeaders allLines

      (* Find boundary from Content-Type header *)
      fun ctypeOf [] = NONE
        | ctypeOf ((n, v) :: rest) =
            if String.map Char.toLower n = "content-type" then SOME v
            else ctypeOf rest

      val boundaryOpt =
        case ctypeOf topHeaders of
          NONE => NONE
        | SOME ct => findBoundary ct

      val parts =
        case boundaryOpt of
          NONE => []
        | SOME boundary =>
            let
              val delim    = "--" ^ boundary
              val endDelim = delim ^ "--"

              (* Split body into sections separated by delimiter lines *)
              fun parseParts lines acc =
                let
                  (* Skip to the next delimiter line (returns list starting at that line) *)
                  fun skipToDelim [] = []
                    | skipToDelim (l :: rest) =
                        if l = delim orelse l = endDelim then l :: rest
                        else skipToDelim rest

                  (* Collect lines until the next delimiter *)
                  fun collectPart [] pAcc = (List.rev pAcc, [])
                    | collectPart (l :: rest) pAcc =
                        if l = delim orelse l = endDelim then (List.rev pAcc, l :: rest)
                        else collectPart rest (l :: pAcc)
                in
                  case skipToDelim lines of
                    [] => List.rev acc               (* no more delimiters *)
                  | (found :: rest) =>
                      if found = endDelim then List.rev acc  (* reached end boundary *)
                      else
                        (* found = delim: rest is the content of next part *)
                        let
                          val (partLines, remaining) = collectPart rest []
                          val (partHeaders, partBodyLines) = parseHeaders partLines
                          fun findCtype [] = "text/plain"
                            | findCtype ((n, v) :: xs) =
                                if String.map Char.toLower n = "content-type" then v
                                else findCtype xs
                          val ctype = findCtype partHeaders
                          val body  = String.concatWith "\n" partBodyLines
                          val part  = { ctype = ctype, body = body }
                        in
                          parseParts remaining (part :: acc)
                        end
                end
            in
              parseParts bodyLines []
            end
    in
      { headers = topHeaders, parts = parts }
    end

  fun serialize ({ headers = _, parts } : message) =
    let
      val nl  = "\n"
      val bnd = "simple"
      fun serPart { ctype, body } =
        "--" ^ bnd ^ nl ^ "Content-Type: " ^ ctype ^ nl ^ nl ^ body
    in
      "Content-Type: multipart/mixed; boundary=" ^ bnd ^ nl ^ nl
      ^ String.concatWith nl (List.map serPart parts)
      ^ nl ^ "--" ^ bnd ^ "--" ^ nl
    end
end
