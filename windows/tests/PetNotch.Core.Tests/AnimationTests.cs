using PetNotch.Core.Animation;

namespace PetNotch.Tests;

public class AnimationTests
{
    private static readonly TimeSpan Frame = TimeSpan.FromSeconds(1.0 / 60);

    [Theory]
    [InlineData(0.4, 0.7)]
    [InlineData(0.4, 1)]
    [InlineData(1.2, 0.3)]
    public void Spring_gives_the_same_result_at_any_frame_rate(double response, double damping)
    {
        var smooth = new SpringState(100, -40);
        for (var i = 0; i < 48; i++) smooth = Spring.Step(smooth, response, damping, 0.2 / 48);

        var coarse = Spring.Step(new(100, -40), response, damping, 0.2);

        Assert.Equal(coarse.Offset, smooth.Offset, 6);
        Assert.Equal(coarse.Velocity, smooth.Velocity, 6);
    }

    [Fact]
    public void Spring_overshoots_only_below_critical_damping()
    {
        static double Lowest(double damping) =>
            Enumerable.Range(1, 200).Min(i => Spring.Step(new(100, 0), 0.4, damping, i * 0.01).Offset);

        Assert.True(Lowest(1) >= 0);
        Assert.True(Lowest(0.6) < -1);
    }

    [Fact]
    public void Animation_ends_exactly_at_the_target_and_completes_once()
    {
        var animator = new Animator();
        var (value, completions) = (0.0, 0);

        animator.Animate("width", 0, 200, MotionTokens.Expand, v => value = v, () => completions++);
        RunUntilIdle(animator);
        animator.Step(Frame);

        Assert.Equal(200, value);
        Assert.Equal(1, completions);
    }

    [Fact]
    public void Interrupted_animation_continues_from_its_position_and_speed()
    {
        var animator = new Animator();
        var values = new List<double>();
        var firstCompleted = false;

        animator.Animate("width", 0, 200, MotionTokens.Expand, values.Add, () => firstCompleted = true);
        Step(animator, 6);
        var before = values[^1];
        animator.Animate("width", 999, 0, MotionTokens.Collapse, values.Add);
        animator.Step(Frame);

        Assert.True(values[^1] > before, "It should still carry its speed before turning back.");
        RunUntilIdle(animator);
        Assert.Equal(0, values[^1]);
        Assert.False(firstCompleted);
    }

    [Fact]
    public void Reduced_motion_removes_movement_but_keeps_fades()
    {
        var animator = new Animator { ReducedMotion = true };
        var (position, opacity, completed) = (0.0, 0.0, false);

        animator.Animate("slide", 0, 50, MotionTokens.Morph, v => position = v, () => completed = true);
        animator.Animate("fade", 0, 1, MotionTokens.FadeIn, v => opacity = v);
        animator.Step(MotionTokens.FadeIn.Delay + Frame);

        Assert.Equal(50, position);
        Assert.True(completed);
        Assert.InRange(opacity, 0.01, 0.99);
    }

    [Fact]
    public void Speed_scales_time()
    {
        static int Frames(double speed)
        {
            var animator = new Animator { Speed = speed };
            animator.Animate("fade", 0, 1, new FadeMotion(TimeSpan.FromSeconds(1)), _ => { });
            return RunUntilIdle(animator);
        }

        Assert.Equal(Frames(1), Frames(2) * 2, 2.0);
    }

    [Fact]
    public void Frame_clock_is_woken_once_and_can_sleep_when_everything_settles()
    {
        var animator = new Animator();
        var wakes = 0;
        animator.Started += () => wakes++;

        animator.Animate("a", 0, 1, MotionTokens.FadeIn, _ => { });
        animator.Animate("b", 0, 1, MotionTokens.FadeIn, _ => { });
        RunUntilIdle(animator);

        Assert.Equal(1, wakes);
        Assert.False(animator.IsActive);
    }

    [Fact]
    public void Nothing_runs_when_the_value_is_already_there()
    {
        var animator = new Animator();
        var completed = false;

        animator.Animate("a", 5, 5, MotionTokens.Morph, _ => { }, () => completed = true);

        Assert.True(completed);
        Assert.False(animator.IsActive);
    }

    [Fact]
    public void Callbacks_can_chain_and_cancel_animations()
    {
        var animator = new Animator();
        var chained = false;

        animator.Animate("a", 0, 1, MotionTokens.FadeOut, _ => { }, () =>
        {
            animator.Cancel("b");
            animator.Animate("c", 0, 1, MotionTokens.FadeOut, _ => { }, () => chained = true);
        });
        animator.Animate("b", 0, 1, new FadeMotion(TimeSpan.FromSeconds(9)), _ => { }, () => Assert.Fail("Canceled"));
        RunUntilIdle(animator);

        Assert.True(chained);
    }

    [Fact]
    public void Stalled_frame_does_not_jump_to_the_end()
    {
        var animator = new Animator();
        var value = 0.0;

        animator.Animate("a", 0, 100, MotionTokens.Expand, v => value = v);
        animator.Step(TimeSpan.FromSeconds(5));

        Assert.InRange(value, 1, 60);
    }

    private static void Step(Animator animator, int frames)
    {
        for (var i = 0; i < frames; i++) animator.Step(Frame);
    }

    private static int RunUntilIdle(Animator animator)
    {
        var frames = 0;
        for (; animator.IsActive; frames++)
        {
            Assert.True(frames < 600, "The animation never settles.");
            animator.Step(Frame);
        }
        return frames;
    }

    [Theory]
    [InlineData(60, 60, 60)]
    [InlineData(75, 60, 75)]
    [InlineData(120, 60, 60)]
    [InlineData(144, 60, 72)]
    [InlineData(360, 60, 60)]
    [InlineData(360, 120, 120)]
    [InlineData(60, 30, 30)]
    public void Frames_are_used_at_the_rate_that_is_closest_to_the_wanted_one(double monitor, double limit, double expected)
    {
        var pacer = new FramePacer { Interval = TimeSpan.FromSeconds(1 / limit) };
        var used = Enumerable.Range(0, (int)(10 * monitor)).Count(frame => pacer.Take(TimeSpan.FromSeconds(frame / monitor)) is not null);
        Assert.Equal(expected, used / 10.0, tolerance: 1);
    }

    /// <summary>As WPF gives them to a transparent window on a monitor of 360 Hz.</summary>
    [Fact]
    public void Movement_is_even_when_the_frames_are_not()
    {
        double[] gaps =
        [
            12, 17.2, 4.4, 5.4, 5.1, 15.6, 5.6, 10.5, 4.5, 11, 5.9, 9.6, 4.5, 11.1, 14.7, 6.3, 9.5, 5.1,
            10.7, 3.9, 12, 15.5, 6.6, 5.2, 2.9, 17.8, 15.4, 4.9, 11.4, 5.4, 9, 4.4, 11.2, 15.9, 5.6, 8.3,
        ];
        var (pacer, now, used) = (new FramePacer { Interval = TimeSpan.FromSeconds(1 / 60.0) }, TimeSpan.Zero, new List<double>());
        foreach (var gap in gaps)
        {
            now += TimeSpan.FromMilliseconds(gap);
            if (pacer.Take(now) is { } elapsed) used.Add(elapsed.TotalMilliseconds);
        }
        Assert.Equal(0, used[0]);
        Assert.All(used.Skip(1), elapsed => Assert.InRange(elapsed, 10, 25));
        Assert.Equal(now.TotalMilliseconds - gaps[0], used.Sum(), tolerance: 25);
    }

    [Fact]
    public void A_pause_is_not_part_of_the_movement()
    {
        var pacer = new FramePacer { Interval = TimeSpan.FromSeconds(1 / 60.0) };
        pacer.Take(TimeSpan.FromSeconds(1));
        pacer.Restart();
        Assert.Equal(TimeSpan.Zero, pacer.Take(TimeSpan.FromSeconds(9)));
    }
}
