function s = xvHand(x)
%xvHand Sum a vector. A cross-release test tool with a hand-written
%wrapper, xvHandMCP (test spec S4a). Only the current build has it.

% Copyright 2026 The MathWorks, Inc.

    arguments (Input)
        x double  % The values to sum
    end
    arguments (Output)
        s (1,1) double  % The sum of the values
    end
    s = sum(x, "all");
end
