function out = xvcShape()
%xvcShape Report the shape of the xvc classes as this archive sees it. The
%negative control's MCP tool: the control's two archives get xvc.* classes
%with the same names and different shapes (writeControlClasses: a default,
%a property, a constant and an enumeration member), so in one worker the
%second archive sees the first's shape. tCrossRelease must detect that
%through the same MCP call set, normalization and checks the pair tests
%use.

% Copyright 2026 The MathWorks, Inc.

    arguments (Output)
        out (1,1) string  % The shape, as JSON text
    end
    s = xvc.Shape();
    r.tag = s.Tag;
    r.hasExtra = isprop(s, "Extra");
    r.max = xvc.Limits.Max;
    % Named directly, so dependency analysis packages the enumeration.
    r.first = string(xvc.Color.Red);
    r.colors = numel(enumeration("xvc.Color"));
    out = string(jsonencode(r));
end
