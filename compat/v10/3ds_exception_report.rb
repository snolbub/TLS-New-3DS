# Log the class/name and location of Ruby exceptions, without exporting scripts.
module ThreeDSExceptionReport
  @seen = {}
  @busy = false
  @count = 0

  def self.record(event)
    return if @busy || @count >= 60
    @busy = true
    begin
      error = event.raised_exception
      next_class = error.class.name
      location = "#{event.path}:#{event.lineno}".gsub(/[\r\n]/, " ")
      detail = if error.is_a?(NameError)
        receiver = begin
          value = error.receiver
          value.is_a?(Module) ? value.name : value.class.name
        rescue StandardError
          nil
        end
        "name=#{error.name}; receiver=#{receiver}"
      else
        error.message.to_s.lines.first.to_s.strip.byteslice(0, 200)
      end
      label = "Exception: #{next_class}; #{detail}; at #{location.byteslice(0, 180)}"
      return if @seen[label]
      @seen[label] = true
      @count += 1
      ThreeDSWin32Extras.report(label)
    rescue StandardError
      nil
    ensure
      @busy = false
    end
  end
end

begin
  ThreeDSExceptionReport::TRACE = TracePoint.new(:raise) { |event| ThreeDSExceptionReport.record(event) }
  ThreeDSExceptionReport::TRACE.enable
  ThreeDSWin32Extras.report("Ruby exception trace enabled")
rescue StandardError, NotImplementedError => e
  ThreeDSWin32Extras.report("Ruby exception trace unavailable: #{e.class}")
end
