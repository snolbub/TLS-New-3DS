# RGSS script syntax preflight. Compile only, never evaluate a candidate.
# A narrowly scoped, unambiguous correction may be applied to the in-memory
# source of the reported failing script. The game archive is never written.
module ThreeDSSyntaxPreflight
  TARGET_NAME = "Battle Bust Config"
  TARGET_INDEX = 212
  # Fingerprint of the user-supplied script data, not any bundled game source.
  VERIFIED_SCRIPT_ID = 41753472
  VERIFIED_SOURCE_BYTES = 26165
  VERIFIED_SOURCE_CRC = 0xb0671c40
  VERIFIED_FIXED_CRC = 0x8a2444a9
  VERIFIED_COMMA_OFFSET = 15039
  MAX_SOURCE = 2 * 1024 * 1024
  MAX_TRIALS = 20
  KEYWORDS = %w[BEGIN END alias and begin break case class def defined? do else
    elsif end ensure false for if in module next nil not or redo rescue retry
    return self super then true undef unless until when while yield].freeze
  OPS = %w[=> :: == === != <= >= && || ** += -= *= /= ... .. ||= &&= << >>].sort_by { |x| -x.length }.freeze

  def self.report(message)
    ThreeDSWin32Extras.report("Syntax preflight: #{message}")
  end

  def self.source_for(entry)
    source = entry[3]
    return source if source.is_a?(String)
    decoded_original(entry)
  end

  def self.compile(source, index)
    RubyVM::InstructionSequence.compile(source, "3ds_preflight_#{index}", "3ds_preflight_#{index}", 1)
    [true, []]
  rescue SyntaxError => error
    failures = []
    error.message.to_s.each_line do |line|
      match = /\A3ds_preflight_\d+:(\d+):\s*(.+)/.match(line.strip)
      next unless match
      detail = match[2]
      next unless detail.include?("syntax error") || detail.include?("unterminated") ||
                  detail.include?("invalid") || detail.include?("reserved")
      failures << [match[1].to_i, detail.byteslice(0, 150)]
    end
    failures = [[0, "Parser rejected source; no line number available"]] if failures.empty?
    [false, failures.uniq]
  rescue StandardError => error
    [false, [[0, "Compiler unavailable or failed: #{error.class}"]]]
  end

  # Redact identifiers, numeric values, string contents and comments; preserve
  # Ruby delimiters, operators, keywords, line numbers and indentation only.
  def self.skeleton(line)
    source = line.to_s.b
    indent = source[/\A[ \t]*/n].to_s
    index, tokens = indent.bytesize, []
    while index < source.bytesize && tokens.length < 80
      c = source.getbyte(index)
      if c == 32 || c == 9 || c == 10 || c == 13
        index += 1
      elsif c == 35
        tokens << "#comment"
        break
      elsif c == 34 || c == 39 || c == 96
        quote = c
        index += 1
        closed = false
        while index < source.bytesize
          b = source.getbyte(index)
          if b == 92
            index += 2
          elsif b == quote
            closed = true
            index += 1
            break
          elsif b == 10 || b == 13
            break
          else
            index += 1
          end
        end
        tokens << (closed ? "#{quote.chr}text#{quote.chr}" : "#{quote.chr}OPEN")
      elsif (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95
        tail = source.byteslice(index..-1)
        word = tail[/\A[A-Za-z_][A-Za-z0-9_]*[!?]?/n]
        if word
          tokens << (KEYWORDS.include?(word) ? word : (c >= 65 && c <= 90 ? "CONST" : "id"))
          index += word.bytesize
        else
          index += 1
        end
      elsif c >= 48 && c <= 57
        number = source.byteslice(index..-1)[/\A[0-9][0-9A-Fa-fxX_.]*/n]
        tokens << "num"
        index += number ? number.bytesize : 1
      elsif c >= 128
        tokens << "nonascii"
        index += 1
      else
        op = OPS.find { |candidate| source.byteslice(index, candidate.bytesize) == candidate }
        if op
          tokens << op
          index += op.bytesize
        elsif "()[]{}.,:;=+-*/%|&!<>?~^@$\\\"".bytes.include?(c)
          tokens << c.chr
          index += 1
        else
          tokens << "other"
          index += 1
        end
      end
    end
    "indent=#{indent.bytesize} #{tokens.join(' ')}"
  rescue StandardError
    "(redaction unavailable)"
  end

  def self.report_context(source, errors)
    lines = source.lines
    indices = []
    errors.first(6).each do |line, _|
      next if line <= 0
      first = [line - 16, 1].max
      last = [line + 6, lines.size].min
      indices.concat((first..last).to_a) if first <= last
    end
    indices.uniq.sort.first(90).each do |line|
      report("#{line}: #{skeleton(lines[line - 1])}")
    end
  end

  def self.replace_line(source, index, replacement)
    lines = source.lines
    return nil unless index >= 0 && index < lines.size
    lines[index] = replacement
    lines.join
  end

  # A dangling separator after a single return literal before end is not a
  # valid Ruby 3 statement. This preserves the literal and every other line.
  # Only match an entire single-line return of a quoted string.
  def self.dangling_return_candidate(source, errors)
    lines = source.lines
    errors.each do |line_no, detail|
      next unless line_no >= 2 && line_no <= lines.size
      next unless detail.include?("unexpected") && detail.include?("end")
      ending = lines[line_no - 1]
      next unless ending.match?(/\A[ \t]*end[ \t]*(?:#[^\r\n]*)?(?:\r?\n)?\z/)
      previous = line_no - 2
      line = lines[previous]
      match = /\A([ \t]*return[ \t]+(?:"(?:\\.|[^"\\\r\n])*"|'(?:\\.|[^'\\\r\n])*')[ \t]*),([ \t]*(?:#[^\r\n]*)?(?:\r?\n)?)\z/.match(line)
      next unless match
      candidate = replace_line(source, previous, match[1] + match[2])
      return ["remove dangling comma after single return literal at line #{previous + 1}", candidate]
    end
    nil
  end

  def self.structural_candidates(source, failures)
    result = []
    lines = source.lines
    failures.first(5).each do |line_no, detail|
      next unless line_no > 0 && line_no <= lines.size
      i = line_no - 1
      line = lines[i]
      if detail.include?("unexpected") && detail.include?("end") &&
         line.match?(/\A[ \t]*end[ \t]*(?:#[^\r\n]*)?(?:\r?\n)?\z/)
        indent = line[/\A[ \t]*/].to_s
        newline = line.end_with?("\r\n") ? "\r\n" : (line.end_with?("\n") ? "\n" : "")
        result << ["comment unmatched standalone end at #{line_no}",
                   replace_line(source, i, indent + "# 3DS syntax repair: unmatched end" + newline)]
        # Try closing a data literal instead of a block, preserving all data.
        ["}", "]"].each do |closing|
          result << ["replace standalone end with #{closing} at #{line_no}",
                     replace_line(source, i, line.sub(/\A([ \t]*)end\b/) { $1 + closing })]
        end
        if detail.include?("expecting") && detail.include?("}")
          result << ["insert missing closing brace before end at #{line_no}",
                     replace_line(source, i, indent + "}" + "\n" + line)]
        end
      end
      # A hash label immediately following a standalone close delimiter may
      # require the separator omitted by older source. Never insert into strings.
      if line.include?("=>") && line.match?(/\A[ \t]*(?:["']|:[A-Za-z_])/)
        prev = i - 1
        prev -= 1 while prev >= 0 && lines[prev].match?(/\A[ \t]*(?:#[^\r\n]*)?(?:\r?\n)?\z/)
        if prev >= 0 && lines[prev].match?(/\A[ \t]*[\}\]\)][ \t]*(?:#[^\r\n]*)?(?:\r?\n)?\z/)
          changed = lines[prev].sub(/\A([ \t]*[\}\]\)])/,"\\1,")
          result << ["insert separator after closing delimiter at #{prev + 1}",
                     replace_line(source, prev, changed)]
        end
      end
    end
    result.select { |_, text| text && text != source }.uniq { |_, text| text }
  end

  def self.apply(entry, source, repair, reason)
    # The source is already resident in this device's memory. Do not change
    # the encrypted on-disk archive or compressed data entry.
    if source.equal?(entry[3]) && !source.frozen?
      source.replace(repair)
      entry[3] = source
    else
      entry[3] = repair
    end
    report("APPLIED in-memory, compile-validated repair: #{reason}")
  end

  def self.decoded_original(entry)
    return nil unless defined?(Zlib::Inflate) && entry[2].is_a?(String)
    return nil if entry[2].bytesize > 524288
    raw = Zlib::Inflate.inflate(entry[2])
    raw if raw.bytesize <= MAX_SOURCE
  rescue StandardError
    nil
  end

  def self.repair_target(entry, index)
    source = source_for(entry)
    unless source && source.bytesize <= MAX_SOURCE
      report("Target #{index} source unavailable or exceeds safety limit.")
      return
    end
    report("Target #{index}: #{source.bytesize} bytes, #{source.lines.size} lines, encoding=#{source.encoding.name}, valid=#{source.valid_encoding?}")
    good, errors = compile(source, index)
    if good
      report("Target #{index} compiles unchanged; no syntax modifications applied.")
      return
    end
    errors.each { |line, detail| report("Original parser line #{line}: #{detail}") }

    # Exact verification against the user-supplied data. Only delete
    # one byte when the entire source fingerprint matches.
    if defined?(Zlib) && Zlib.respond_to?(:crc32) &&
       entry[0].to_i == VERIFIED_SCRIPT_ID &&
       source.bytesize == VERIFIED_SOURCE_BYTES &&
       Zlib.crc32(source.b) == VERIFIED_SOURCE_CRC &&
       source.getbyte(VERIFIED_COMMA_OFFSET) == 44
      raw = source.b
      repaired = (raw.byteslice(0, VERIFIED_COMMA_OFFSET) +
                  raw.byteslice(VERIFIED_COMMA_OFFSET + 1..-1)).force_encoding(source.encoding)
      if Zlib.crc32(repaired.b) == VERIFIED_FIXED_CRC && compile(repaired, index)[0]
        apply(entry, source, repaired, "verified one-byte return-comma repair")
        report("Target #{index} matches supplied data and compiles after exact repair.")
        return
      end
      report("Verified byte edit failed compile verification; original retained.")
    else
      report("Exact user-supplied fingerprint unavailable or different; trying guarded syntax-pattern correction.")
    end

    # The hardware diagnostic localized the initial parser error to the
    # line following a single return literal with a dangling comma.
    # Test that precise one-character local repair first.
    candidate = dangling_return_candidate(source, errors)
    if candidate
      reason, repaired = candidate
      good_after, remaining = compile(repaired, index)
      if good_after
        apply(entry, source, repaired, reason)
        report("Target #{index} compiles successfully after the targeted repair.")
        return
      else
        report("Targeted return-comma repair did not fully compile; original preserved.")
        remaining.first(6).each { |line, detail| report("Candidate parser line #{line}: #{detail}") }
      end
    else
      report("Reported return-comma pattern not found; no targeted edit applied.")
    end
    report_context(source, errors)

    # If the engine's in-memory source differs from the original decoded
    # bytes, prefer an unchanged original that already compiles.
    original = decoded_original(entry)
    if original
      report("Decoded archive source bytes match loaded source: #{original.b == source.b}")
      if original.b != source.b
        candidate = original.dup.force_encoding(source.encoding)
        if compile(candidate, index)[0]
          apply(entry, source, candidate, "restore unchanged decoded archive source")
          return
        end
      end
    else
      report("Decoded archive comparison unavailable.")
    end

    # Pure encoding and line ending compatibility candidates. No source values
    # are invented or removed.
    variants = []
    utf8 = source.dup.force_encoding(Encoding::UTF_8)
    variants << ["preserve bytes as UTF-8", utf8] if utf8.valid_encoding? && source.encoding != Encoding::UTF_8
    if source.b.start_with?("\xef\xbb\xbf".b)
      variants << ["strip UTF-8 byte-order mark", source.byteslice(3..-1).dup.force_encoding(Encoding::UTF_8)]
    end
    if source.include?("\r\n")
      variants << ["normalize CRLF line endings", source.gsub("\r\n", "\n")]
    end
    variants.each do |reason, candidate|
      next if candidate == source && candidate.encoding == source.encoding
      if compile(candidate, index)[0]
        apply(entry, source, candidate, reason)
        return
      end
    end

    # Try narrowly scoped delimiter fixes, never arbitrary script skipping.
    # Require the ENTIRE script to compile, and prefer no fix if multiple
    # distinct structural changes could make it parse.
    tested = {}
    queue = structural_candidates(source, errors).map { |label, candidate| [label, candidate, 1] }
    successes = []
    trial = 0
    until queue.empty? || trial >= MAX_TRIALS
      label, candidate, depth = queue.shift
      next if tested[candidate]
      tested[candidate] = true
      trial += 1
      ok, new_errors = compile(candidate, index)
      if ok
        successes << [label, candidate]
      else
        report("Trial #{trial} (#{label}): rejected, first parser line #{new_errors.first[0]}")
        # A second tiny correction can be tried if the first reduces errors or
        # moves the earliest parser failure forward. No more than two edits.
        old_first = errors.first[0]
        new_first = new_errors.first[0]
        if depth == 1 && (new_errors.size < errors.size || new_first > old_first)
          structural_candidates(candidate, new_errors).first(4).each do |next_label, next_candidate|
            queue << ["#{label}; #{next_label}", next_candidate, 2]
          end
        end
      end
    end
    successes.uniq! { |_, value| value }
    if successes.size == 1 && queue.empty?
      label, candidate = successes.first
      apply(entry, source, candidate, label)
    elsif successes.size == 1 && trial < MAX_TRIALS
      label, candidate = successes.first
      apply(entry, source, candidate, label)
    elsif successes.empty?
      report("No compile-valid conservative repair found in #{trial} trials. Original source preserved.")
    else
      report("Ambiguous structural repairs (#{successes.size} valid candidates). Original source preserved.")
    end
  rescue StandardError => error
    report("Target repair failed safely: #{error.class}")
  end

  def self.run
    unless defined?(RubyVM::InstructionSequence) && RubyVM::InstructionSequence.respond_to?(:compile)
      report("Ruby compile-only API unavailable.")
      return
    end
    scripts = defined?($RGSS_SCRIPTS) ? $RGSS_SCRIPTS : nil
    unless scripts.is_a?(Array)
      report("Loaded script array unavailable.")
      return
    end
    target = scripts.index { |entry| entry.is_a?(Array) && entry[1].to_s == TARGET_NAME }
    target ||= TARGET_INDEX if scripts[TARGET_INDEX].is_a?(Array) && scripts[TARGET_INDEX][1].to_s.include?(TARGET_NAME)
    unless target
      report("Reported target script not found; no automatic changes applied.")
      return
    end
    repair_target(scripts[target], target)
    # Discover later syntax problems in advance. Compile only the remaining
    # entries, with a bounded total size to protect the 3DS's memory.
    checked, failed, bytes = 0, 0, 0
    scripts.each_with_index do |entry, index|
      next unless index > target && entry.is_a?(Array)
      source = source_for(entry)
      next unless source && source.bytesize <= MAX_SOURCE
      break if bytes + source.bytesize > 3 * 1024 * 1024
      bytes += source.bytesize
      good, errors = compile(source, index)
      checked += 1
      unless good
        failed += 1
        errors.first(3).each { |line, detail| report("Later script #{index} line #{line}: #{detail}") }
      end
      GC.start if checked % 4 == 0
    end
    report("Later script compile scan: #{checked} checked, #{failed} rejected.")
  rescue StandardError => error
    report("Preflight stopped safely: #{error.class}")
  end
end
ThreeDSSyntaxPreflight.run
