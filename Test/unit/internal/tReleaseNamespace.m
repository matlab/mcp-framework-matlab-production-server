classdef tReleaseNamespace < matlab.unittest.TestCase
% releaseNamespace, the one statement of where a renamed release's classes
% live, in each of its forms, and plainClassName, its inverse (release
% review V-16). The names are built from pieces so that a renamed copy's
% tests check the same rule.

% Copyright 2026 The MathWorks, Inc.

    properties (Constant, Access = private)
        Root = "prodserver" + ".mcp"   % renameClasses:ok
    end

    methods (Test)
        function itsForms(test)
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace("1.7.1"), test.Root + ".internal.r1_7_1");
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace(), test.Root + ".internal.r");
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace("1.7.1", Form="folder"), ...
                "+prodserver/+mcp/+internal/+r1_7_1");
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace(Form="folder"), ...
                "+prodserver/+mcp/+internal/+r");
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace(Form="parent"), test.Root + ".internal");
            test.verifyEqual(prodserver.mcp.internal.releaseNamespace(Form="root"), test.Root);
            [~, anyName] = prodserver.mcp.internal.releaseNamespace(Form="folder");
            test.verifyTrue(matches("+prodserver/+mcp/+internal/+r12_0_3", anyName));
            [~, anyName] = prodserver.mcp.internal.releaseNamespace();
            test.verifyTrue(matches(test.Root + ".internal.r12_0_3", anyName));
            test.verifyFalse(matches(test.Root + ".internal.r12_0", anyName));
        end

        function plainClassNameGoesBack(test)
            renamed = test.Root + [".internal.r1_7_1.a.B"; ".internal.r12_0_3.C"; ".a.B"; ".internal.Other"];
            [plain, release] = prodserver.mcp.internal.plainClassName(renamed);
            test.verifyEqual(plain, test.Root + [".a.B"; ".C"; ".a.B"; ".internal.Other"]);
            test.verifyEqual(release(1:2), ["1.7.1"; "12.0.3"]);
            test.verifyTrue(all(ismissing(release(3:4))));
            [plain, release] = prodserver.mcp.internal.plainClassName(test.Root + ".internal.r1_7_1");
            test.verifyEqual([plain, release], [test.Root, "1.7.1"], "A release's namespace itself.");
        end

        function forwardAndBackAgree(test)
            ns = prodserver.mcp.internal.releaseNamespace("2.0.1");
            test.verifyEqual(prodserver.mcp.internal.plainClassName(ns + ".io.X"), test.Root + ".io.X");
        end
    end
end
