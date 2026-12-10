function [x, converted, others] = plainDefinition(x, where)
%plainDefinition Keep values of the framework's own classes out of data that
%build saves in an archive.
%   [X, CONVERTED, OTHERS] = plainDefinition(X) searches X's structs, cells,
%   tables, timetables, dictionaries (keys and values) and containers.Map
%   values for values whose class is one of the framework's: its name starts
%   with "prodserver.", plain or renamed. Each framework enumeration becomes
%   text, its members' names, and CONVERTED lists their paths and classes,
%   as a column. Any other framework value is left as it is and listed in
%   OTHERS: it has no safe text form, so build must not save it.
%
%   Loading a saved framework value in a worker where another copy of its
%   class was removed can crash the worker (implementation plan MV-23).
%   Text works where code expects a member: comparisons and ismember accept
%   it, and an arguments block declared as the enumeration converts it.
%   Values of MATLAB's own classes, such as import='s
%   matlab.io.ImportOptions, come from the Runtime and are left alone.
%
%   [X, CONVERTED, OTHERS] = plainDefinition(X, WHERE) starts each path
%   with WHERE.
%
%   Objects of other classes aren't searched inside, since reading their
%   properties can run their code: a class of yours whose property holds a
%   framework value is saved as it is.

% Copyright 2026 The MathWorks, Inc.

    arguments
        x
        where (1,1) string = ""
    end
    converted = strings(0, 1);
    others = strings(0, 1);
    if startsWith(class(x), "prodserver.") % renameClasses:ok
        if metaclass(x).Enumeration
            converted = where + ": " + class(x);
            x = string(x);
        else
            others = where + ": " + class(x);
        end
    elseif isstruct(x)
        for i = 1:numel(x)
            for f = string(fieldnames(x))'
                path = where + "." + f;
                if ~isscalar(x)
                    path = where + "(" + i + ")." + f;
                end
                [x(i).(f), c, o] = prodserver.mcp.internal.plainDefinition(x(i).(f), path);
                converted = [converted; c]; %#ok<AGROW>
                others = [others; o]; %#ok<AGROW>
            end
        end
    elseif iscell(x)
        for i = 1:numel(x)
            [x{i}, c, o] = prodserver.mcp.internal.plainDefinition(x{i}, where + "{" + i + "}");
            converted = [converted; c]; %#ok<AGROW>
            others = [others; o]; %#ok<AGROW>
        end
    elseif istable(x) || istimetable(x)
        % Only a hand-built definition= could hold one: resources' contents
        % must be text, uint8 or a function handle.
        for v = string(x.Properties.VariableNames)
            [value, c, o] = prodserver.mcp.internal.plainDefinition(x.(v), where + "." + v);
            if ~isempty(c)
                x.(v) = value;
            end
            converted = [converted; c]; %#ok<AGROW>
            others = [others; o]; %#ok<AGROW>
        end
    elseif isa(x, "dictionary")
        if isConfigured(x) && numEntries(x) > 0
            [k, ck, ok] = prodserver.mcp.internal.plainDefinition(keys(x), where + ".keys");
            [v, cv, ov] = prodserver.mcp.internal.plainDefinition(values(x), where + ".values");
            if ~isempty([ck; cv])
                x = dictionary(k, v);
            end
            converted = [ck; cv];
            others = [ok; ov];
        end
    elseif isa(x, "containers.Map")
        % A handle: a changed Map is a new one, so the caller's isn't changed.
        names = keys(x);
        contents = values(x);
        changed = false;
        for i = 1:numel(contents)
            [contents{i}, c, o] = prodserver.mcp.internal.plainDefinition(contents{i}, ...
                where + "(" + string(names{i}) + ")");
            changed = changed || ~isempty(c);
            converted = [converted; c]; %#ok<AGROW>
            others = [others; o]; %#ok<AGROW>
        end
        if changed
            x = containers.Map(names, contents, UniformValues=false);
        end
    end
    % Other objects aren't searched: their properties can run their own code
    % (get methods, Dependent properties). A class of yours that holds a
    % framework value is saved as it is.
end
