function s = xvSum(x)
%xvSum Sum a vector. A cross-release test tool: an input of no declared
%size, which builds from 1.4 on pass by reference (a URL or URI input).

% Copyright 2026 The MathWorks, Inc.

    arguments (Input)
        x double  % The values to sum
    end
    arguments (Output)
        s (1,1) double  % The sum of the values
    end
    s = sum(x, "all");
end
