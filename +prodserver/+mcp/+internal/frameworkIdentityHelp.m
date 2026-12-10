function out = frameworkIdentityHelp(identity, opts)
%frameworkIdentityHelp The framework identity, as an archive's discovery help
%text carries it.
%   TEXT = frameworkIdentityHelp(ID) is the sentence build puts in the help
%   of mcpHandler's function signature, which /api/discovery shows:
%   "MCP-Framework-Identity: dev-877b7e0957d18fc2." or
%   "MCP-Framework-Identity: 1.7.1." (frameworkIdentity).
%
%   ID = frameworkIdentityHelp(Help=HELP) reads it back from the help text
%   HELP, or is missing if HELP names no identity: an archive built before
%   1.7.1, or one built with discovery=false, whose help is empty.
%
%   deploy reads every archive's identity this way, from one discovery
%   request, without running any archive. One function writes and reads
%   the text, so the two can't drift.

% Copyright 2026 The MathWorks, Inc.

    arguments
        identity (1,1) string = missing
        opts.Help string = string.empty
    end
    key = "MCP-Framework-Identity: ";
    if isempty(opts.Help)
        out = key + identity + ".";
        return
    end
    out = string(missing);
    for h = reshape(opts.Help, 1, [])
        % The identity is one word; the sentence's full stop isn't part of it.
        t = regexp(h, regexptranslate("escape", key) + "(\S*[^\s.])", "tokens", "once");
        if ~isempty(t)
            out = t(1);
            return
        end
    end
end
