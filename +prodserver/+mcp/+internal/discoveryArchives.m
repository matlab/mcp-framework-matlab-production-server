function archives = discoveryArchives(listed)
%discoveryArchives The archives a server's /api/discovery lists, and what
%their MCP handler's signature says.
%   ARCHIVES = discoveryArchives(LISTED) takes the decoded "archives" field
%   of a discovery answer and returns a struct array, one element per
%   archive, with fields:
%     name   the name it was deployed under. Each archive is a field of
%            LISTED, but jsondecode renames one that isn't a MATLAB
%            identifier; its UUID begins with the name it was built under,
%            which undoes the renaming.
%     isMCP  whether its functions include prodserver.mcp.internal.
%            mcpHandler: whether it hosts an MCP server.
%     help   the help text of mcpHandler's signatures, as a string row
%            (empty if none, or if the archive was built with
%            discovery=false).
%
%   deploy uses it to read archives' framework identities (frameworkIdentityHelp);
%   the client uses the names to suggest one when an endpoint isn't found.

% Copyright 2026 The MathWorks, Inc.

    archives = struct("name", {}, "isMCP", {}, "help", {});
    if ~isstruct(listed)
        return
    end
    for field = string(fieldnames(listed))'
        entry = listed.(field);
        a = struct("name", field, "isMCP", false, "help", strings(1, 0));
        if isstruct(entry) && isfield(entry, "archiveUuid")
            built = regexprep(string(entry.archiveUuid), ...
                "_[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", "");
            if built ~= field && matlab.lang.makeValidName(built) == field
                a.name = built;
            end
        end
        if isstruct(entry) && isfield(entry, "functions") && isstruct(entry.functions)
            % jsondecode makes the dotted function name a valid field name.
            fcns = string(fieldnames(entry.functions));
            handler = fcns(endsWith(fcns, "mcpHandler"));
            a.isMCP = ~isempty(handler);
            for f = handler'
                a.help = [a.help, signatureHelp(entry.functions.(f))];
            end
        end
        archives(end + 1) = a; %#ok<AGROW>
    end
end

function help = signatureHelp(fcn)
% The help of every signature of FCN. jsondecode makes the signatures a
% struct, a struct array or a cell array, depending on how many there are
% and whether their fields agree; "help": null decodes as [].
    help = strings(1, 0);
    if ~isstruct(fcn) || ~isfield(fcn, "signatures")
        return
    end
    sigs = fcn.signatures;
    if isstruct(sigs)
        sigs = num2cell(sigs);
    end
    for s = reshape(sigs, 1, [])
        if isstruct(s{1}) && isfield(s{1}, "help")
            h = string(s{1}.help);
            help = [help, h(:)']; %#ok<AGROW>
        end
    end
end
