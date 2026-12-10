function identity = savedFrameworkIdentity(file, variable)
%savedFrameworkIdentity The framework identity a definition file records.
%   ID = savedFrameworkIdentity(FILE, VARIABLE) loads VARIABLE from the
%   definition file FILE and returns it as a string, or missing if FILE has
%   no such variable (an archive built before 1.7.1) or can't be read. No
%   warning for a missing variable. deployedFrameworkIdentity (in the
%   worker) and archiveFrameworkIdentity (on the client, from a .ctf) share
%   it.
%
%   A function, not a method of a class: deployedFrameworkIdentity calls it
%   while MCPConstants initializes.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string
        variable (1,1) string
    end
    identity = string(missing);
    try
        quiet = warning("off", "MATLAB:load:variableNotFound");
        restore = onCleanup(@() warning(quiet));
        saved = load(file, variable);
        if isfield(saved, variable)
            identity = string(saved.(variable));
        end
    catch
        % No definition file, or not a MAT-file: no identity to report.
    end
end
