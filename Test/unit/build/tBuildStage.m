classdef tBuildStage < matlab.unittest.TestCase

% Copyright 2025-2026 The MathWorks, Inc.

    methods(Test)

        function lessThan(test)
        % Test relational operator less-than.

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper;
            s1 = prodserver.mcp.internal.r1_7_1.BuildStage.Deploy;
            test.verifyTrue(s0 < s1, "Wrapper < Deploy");

            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Deploy, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            test.verifyTrue(all(s0 < s1), "Wrapper < All others");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition ];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            test.verifyTrue(all(s0 < s1), "Wrapper + Definition < Archive + Routes");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes ];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition];
            test.verifyEqual(s0 < s1, [true, false], "Interleaved");

        end

        function greaterThan(test)
        % Test relational operator greater-than.

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Deploy;
            s1 = prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper;
            test.verifyTrue(s0 > s1, "Deploy > Wrapper");

            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            test.verifyTrue(all(s0 > s1), "Deploy > All others");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition ];
            test.verifyTrue(all(s0 > s1), "Archive + Routes > Wrapper + Definition");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes ];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition];
            test.verifyEqual(s0 > s1, [false, true], "Interleaved");

        end

        function greaterEqual(test)
        % Test relational operator greater-than-or-equal-to.

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Archive;
            s1 = prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper;
            test.verifyTrue(s0 >= s1, "Archive >= Wrapper");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Deploy;
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Deploy, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            test.verifyTrue(all(s0 >= s1), "Deploy > All others");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition ];
            test.verifyTrue(all(s0 >= s1), "Archive + Routes >= Wrapper + Definition");

            s0 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes ];
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition];
            test.verifyEqual(s0 >= s1, [false, true], "Interleaved");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Order;
            s1 = flip(s0);
            test.verifyEqual(s0 >= s1, [false, false, true, true, true], ...
                "Reversed");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Order;
            s1 = s0;
            test.verifyTrue(all(s0 >= s1), "Equal");
        end

        function lessEqual(test)
        % Test relational operator less-than-or-equal-to.

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper;
            s1 = prodserver.mcp.internal.r1_7_1.BuildStage.Archive;
            test.verifyTrue(s0 <= s1, "Wrapper <= Archive");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper;
            s1 = [ prodserver.mcp.internal.r1_7_1.BuildStage.Deploy, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Wrapper, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Definition, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Archive, ...
                prodserver.mcp.internal.r1_7_1.BuildStage.Routes];
            test.verifyTrue(all(s0 <= s1), "Wrapper <= All others");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Order;
            s1 = flip(s0);
            test.verifyEqual(s0 <= s1, [true, true, true, false, false ], ...
                "Reversed");

            s0 = prodserver.mcp.internal.r1_7_1.BuildStage.Order;
            s1 = s0;
            test.verifyTrue(all(s0 <= s1), "Equal");
        end

    end
end