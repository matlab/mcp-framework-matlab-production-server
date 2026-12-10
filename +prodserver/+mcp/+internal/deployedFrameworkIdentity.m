function [identity, variable, file] = deployedFrameworkIdentity()
%deployedFrameworkIdentity The framework identity this archive was made with.
%   ID = deployedFrameworkIdentity() is the framework identity build saved
%   in this archive's definition file: the release ("1.7.1") for a
%   framework whose classes carry the release in their names, or
%   "dev-<hash>" for one with plain class names, a source tree (see
%   frameworkIdentity). Empty outside a deployed archive, and in an archive
%   built before 1.7.1.
%
%   [~, VARIABLE, FILE] = deployedFrameworkIdentity() is the name of the
%   variable build saves it in, and the definition file it reads:
%   MCPConstants.DefinitionFile, written out here because this can't name
%   MCPConstants (a unit test checks the two agree).
%
%   Functions resolve per archive, so in a worker each archive gets its own
%   answer. MCPConstants.FrameworkIdentity calls this to set its value, and
%   a class's Constant values come from the first archive to load it, so
%   that property reports the first archive's identity (see frameworkGuard).
%
%   It names neither MCPConstants nor any other framework class: it runs
%   while MCPConstants is being initialized, and in a worker where another
%   release may have loaded those classes first.

% Copyright 2026 The MathWorks, Inc.

    variable = "mcpFrameworkIdentity";
    file = "McpServices.mat";
    persistent cached
    if isempty(cached)
        cached = "";
        if isdeployed
            % No definition file, or one without the variable: an archive
            % the guard can't place, and "".
            found = prodserver.mcp.internal.savedFrameworkIdentity(file, variable);
            if ~ismissing(found)
                cached = found;
            end
        end
    end
    identity = cached;
end
