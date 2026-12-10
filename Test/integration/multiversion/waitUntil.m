function ok = waitUntil(condition, seconds, interval)
%waitUntil Wait for a condition, for at most a given time.
%   OK = waitUntil(CONDITION, SECONDS, INTERVAL) calls CONDITION, a function
%   of no arguments returning true or false, every INTERVAL seconds until
%   it returns true or SECONDS have passed, and returns whether it did. An
%   error from CONDITION counts as false. The time is measured, not counted
%   in tries, so a slow condition (a request with its own timeout) can't
%   stretch the wait past SECONDS by much, and a caller's message can say
%   how long it waited.

% Copyright 2026 The MathWorks, Inc.

    arguments
        condition (1,1) function_handle
        seconds (1,1) double {mustBePositive}
        interval (1,1) double {mustBePositive} = 2
    end
    started = tic;
    while true
        try
            ok = logical(condition());
        catch
            ok = false;
        end
        if ok || toc(started) >= seconds
            return
        end
        pause(min(interval, max(0, seconds - toc(started))));
    end
end
