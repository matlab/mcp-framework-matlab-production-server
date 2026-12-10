function [name, anyRelease] = releaseNamespace(release, opts)
%releaseNamespace The namespace a renamed release's classes live in.
%   NAME = releaseNamespace(RELEASE) is the namespace renameClasses moves
%   the classes of release RELEASE to: "prodserver.mcp.internal.r1_7_1" for
%   "1.7.1". A class keeps the rest of its name below it: a class
%   prodserver.mcp.a.B would become
%   prodserver.mcp.internal.r1_7_1.a.B (plainClassName goes back).
%
%   NAME = releaseNamespace() is the start that every release's namespace
%   shares, "prodserver.mcp.internal.r". [~, ANYRELEASE] =
%   releaseNamespace() is a pattern matching the whole name of any
%   release's namespace, such as "prodserver.mcp.internal.r1_6_9".
%
%   releaseNamespace(..., Form=FORM) gives the same in another form:
%     "name"   - the dotted name, as above (the default);
%     "folder" - the folder, relative to the framework's root, with /:
%                "+prodserver/+mcp/+internal/+r1_7_1", or with no RELEASE
%                its start, "+prodserver/+mcp/+internal/+r". ANYRELEASE
%                matches a whole folder;
%     "parent" - the namespace that holds every release's namespace,
%                "prodserver.mcp.internal";
%     "root"   - the namespace a renamed class's rest of name is relative
%                to, "prodserver.mcp".
%
%   This is the one place the rule is written down. renameClasses writes
%   copies by it, and checkArchive, checkRenamedTree, checkClasses, build
%   (MixedFrameworkCopies), isRenamedCopy, plainClassName and the tests
%   read them by it.
%
%   Why a function, and not a constant on a class or an enumeration
%   member: the worker guard (frameworkGuard) and ping need the rule, and
%   they run before any framework class but MCPConstants may load. A class
%   constant would load its class in the worker. There, the first archive
%   to load a class fixes it for every archive, so in a worker where an
%   earlier release loaded the class first, the constant could be that
%   release's value, or not exist at all. A function has neither problem:
%   each archive runs its own copy of it, and renameClasses moves classes
%   but leaves functions' names alone, so this one name works in a plain
%   copy and a renamed one.

% Copyright 2026 The MathWorks, Inc.

    arguments
        release (1,1) string = ""
        opts.Form (1,1) string {mustBeMember(opts.Form, ["name", "folder", "parent", "root"])} = "name"
    end
    % Not rewritten by renameClasses: it's the rule, not a class's name.
    root = "prodserver.mcp"; % renameClasses:ok
    parent = root + ".internal";
    prefix = parent + ".r";
    digits = digitsPattern + "_" + digitsPattern + "_" + digitsPattern;
    switch opts.Form
        case "parent"
            name = parent;
            anyRelease = prefix + digits;
            return
        case "root"
            name = root;
            anyRelease = prefix + digits;
            return
        case "folder"
            prefix = "+" + replace(prefix, ".", "/+");
    end
    anyRelease = prefix + digits;
    if release == ""
        name = prefix;
    else
        name = prefix + replace(release, ".", "_");
    end
end
