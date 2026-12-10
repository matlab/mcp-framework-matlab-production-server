function tf = isCommentLine(lines)
%isCommentLine Whether each of LINES, MATLAB code, is a comment line: its
%first character that isn't white space is %. The renaming's flags skip
%them (renameFrameworkNames, renameClasses).

% Copyright 2026 The MathWorks, Inc.

    arguments
        lines string
    end
    tf = startsWith(strtrim(lines), "%");
end
