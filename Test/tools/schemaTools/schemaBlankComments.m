function y = schemaBlankComments(a)
% Double a number. The output's only comment is two blank comment lines,
% which join to whitespace: no description.

% Copyright 2026 The MathWorks, Inc.

    arguments
        a (1,1) double   % The number to double
    end
    arguments (Output)
        %
        %
        y (1,1) double
    end
    y = 2 * a;
end
