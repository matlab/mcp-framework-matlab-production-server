function p = frameworkNamePattern()
%frameworkNamePattern The regular expression for a whole dotted name under
%prodserver.mcp: not preceded by a name character or a dot. The renaming
%matcher (renameFrameworkNames) and build's check of a wrapper's leftover
%names (rewriteWrapper) both find names by it, so they find the same ones.

% Copyright 2026 The MathWorks, Inc.

    p = "(?<![\w.])prodserver\.mcp(\.\w+)+";
end
