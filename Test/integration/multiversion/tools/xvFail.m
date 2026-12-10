function out = xvFail() %#ok<STOUT> it always raises
%xvFail Raise an error. A cross-release test tool: the path a tool error
%takes back to the client.

% Copyright 2026 The MathWorks, Inc.

    arguments (Output)
        out (1,1) double  % Never returned
    end
    error("xv:Deliberate", "xvFail raises this error deliberately.");
end
