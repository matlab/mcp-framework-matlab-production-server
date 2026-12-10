function y = schemaOnlyPragma(a)
% Double a number. The output's only comment is a %#schema pragma, which
% publishes no description.

% Copyright 2026 The MathWorks, Inc.

    arguments
        a (1,1) double   % The number to double
    end
    arguments (Output)
        %#schema { "minimum": 0 }
        y (1,1) double
    end
    y = 2 * a;
end
