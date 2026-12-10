function t = emptyRenamingTable(kind)
%emptyRenamingTable An empty table of what the renaming reports.
%   T = emptyRenamingTable("flags") is the table of flagged lines (File,
%   Line, Reason, Text); emptyRenamingTable("namespaces") the table of
%   rewritten namespace strings (File, Line, From, To). renameFrameworkNames
%   returns them and renameClasses gathers them, so the two share one
%   definition and stack.

% Copyright 2026 The MathWorks, Inc.

    arguments
        kind (1,1) string {mustBeMember(kind, ["flags", "namespaces"])}
    end
    if kind == "flags"
        names = ["File", "Line", "Reason", "Text"];
    else
        names = ["File", "Line", "From", "To"];
    end
    t = table(string.empty(0, 1), zeros(0, 1), string.empty(0, 1), string.empty(0, 1), ...
        VariableNames=names);
end
