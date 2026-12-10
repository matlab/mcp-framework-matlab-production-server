function t = xvTable()
%xvTable Make a three-row table with a datetime column. A cross-release
%test tool: a table output, which only the invertible encoding carries.
%It has a fixed size, so build passes it by value; with no declared size it
%would go by reference.

% Copyright 2026 The MathWorks, Inc.

    arguments (Output)
        t (3,2) table  % A table with a Day (datetime) and a Value column
    end
    Day = datetime(2026, 1, 1) + days(0:2)';
    Value = (1:3)';
    t = table(Day, Value);
end
