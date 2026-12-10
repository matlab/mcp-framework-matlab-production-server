function out = developmentIdentity(hash, opts)
%developmentIdentity The framework identity of a development copy of the
%framework.
%   ID = developmentIdentity(HASH) is the identity a plain-named copy of
%   the framework records, "dev-<HASH>" (frameworkIdentity).
%
%   TF = developmentIdentity(Is=ID) is whether ID names a development
%   copy, as opposed to a release ("1.7.1") or a missing identity (an
%   archive built before 1.7.1). deploy and the worker guard tell them
%   apart this way. One function writes and recognises the form, so a
%   change to it can't leave one of them behind.
%
%   A function, not a constant on a class, for the reason releaseNamespace
%   gives: the worker guard calls it before any framework class but
%   MCPConstants may load.

% Copyright 2026 The MathWorks, Inc.

    arguments
        hash (1,1) string = ""
        opts.Is string = string.empty
    end
    prefix = "dev-";
    if isempty(opts.Is)
        out = prefix + hash;
    else
        out = ~ismissing(opts.Is) & startsWith(opts.Is, prefix);
    end
end
