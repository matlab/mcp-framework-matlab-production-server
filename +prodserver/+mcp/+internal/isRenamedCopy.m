function tf = isRenamedCopy()
%isRenamedCopy Is this copy of the framework one renameClasses wrote?
%   TF = isRenamedCopy() is true when this copy's MCPConstants lives in a
%   release's namespace (releaseNamespace), as in the toolbox a release
%   packages, and false for the plain-named classes of a source tree.
%
%   A function, not a constant on a class, for the reason releaseNamespace
%   gives: the worker guard and ping call it before any other framework
%   class may load, and each archive must get its own copy's answer.

% Copyright 2026 The MathWorks, Inc.

    % renameClasses rewrites this name in a renamed copy, so it then holds
    % the release. Metadata only: MCPConstants isn't initialized.
    mc = ?prodserver.mcp.internal.r1_7_1.MCPConstants;
    tf = startsWith(mc.Name, prodserver.mcp.internal.releaseNamespace());
end
