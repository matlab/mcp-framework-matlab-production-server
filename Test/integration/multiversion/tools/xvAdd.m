function total = xvAdd(a, b)
%xvAdd Add two numbers. A cross-release test tool: scalar inputs and output.

% Copyright 2026 The MathWorks, Inc.

    arguments (Input)
        a (1,1) double  % The first number
        b (1,1) double  % The second number
    end
    arguments (Output)
        total (1,1) double  % The sum of a and b
    end
    total = a + b;
end
