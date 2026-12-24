using PetNotch.Core.Display;
using PetNotch.Core.Island;

namespace PetNotch.Tests;

public class PlacementTests
{
    private static readonly IslandMetrics Metrics = new(RestWidth: 168, RestHeight: 40, PetWidth: 44, PetHeight: 32);

    [Theory]
    [InlineData(1280, 720, 1)]
    [InlineData(1920, 1080, 1.25)]
    [InlineData(2560, 1440, 1.5)]
    [InlineData(3840, 2160, 2)]
    [InlineData(3840, 2160, 3)]
    [InlineData(5120, 1440, 1)]
    [InlineData(1080, 1920, 1)]
    public void Island_is_centered_near_the_top_of_any_monitor(int width, int height, double scale)
    {
        var display = Display(new(0, 0, width, height), scale);

        var position = IslandPlacement.Compute(display, Metrics, 0, 8);

        Assert.True(display.WorkArea.Contains(IslandArea(position)));
        Assert.Equal(width / 2.0, position.Window.X + position.AnchorX * scale, 1.0);
        Assert.Equal(8 * scale, position.Window.Y + position.TopOf(40) * scale, 1.0);
        Assert.False(position.GrowsUp);
    }

    [Fact]
    public void Monitors_with_negative_coordinates_and_a_top_taskbar_are_respected()
    {
        var display = new DisplayInfo("left", "Left", new(-2560, -200, 2560, 1440), new(-2560, -152, 2560, 1392), 1, false);

        var position = IslandPlacement.Compute(display, Metrics, 0, 0);

        Assert.Equal(new PixelRect(-1280 - 228, -152, 456, 520), IslandArea(position));
    }

    [Theory]
    [InlineData(-4000, 0, 0)]
    [InlineData(4000, 0, 1920 - 168)]
    [InlineData(-900, 500, 0)]
    public void Island_reaches_the_edges_and_its_panel_still_fits(double offsetX, double offsetY, int expectedX)
    {
        var display = Display(new(0, 0, 1920, 1080), 1);

        var position = IslandPlacement.Compute(display, Metrics, offsetX, offsetY);

        Assert.True(display.WorkArea.Contains(IslandArea(position)));
        Assert.Equal(expectedX, position.Window.X + position.AnchorX - Metrics.RestWidth / 2);
        Assert.InRange(position.LeftOf(IslandLayout.ExpandedWidth), IslandPosition.Margin, position.Width - IslandLayout.ExpandedWidth - IslandPosition.Margin);
    }

    [Fact]
    public void Island_at_the_bottom_grows_up()
    {
        var display = Display(new(0, 0, 1920, 1080), 1);

        var position = IslandPlacement.Compute(display, Metrics, 0, 4000);

        Assert.True(position.GrowsUp);
        Assert.True(display.WorkArea.Contains(IslandArea(position)));
        Assert.Equal(display.WorkArea.Bottom, position.Window.Y + position.TopOf(300) + 300);
        Assert.Equal(IslandLayout.MaximumExpandedHeight, position.MaximumIslandHeight);
    }

    [Fact]
    public void Small_screens_leave_less_room_for_the_panel()
    {
        var position = IslandPlacement.Compute(Display(new(0, 0, 1280, 720), 2), Metrics, 0, 8);
        var geometry = IslandLayout.For(IslandState.Expanded, 456, 500, Metrics with { MaximumHeight = position.MaximumIslandHeight });

        Assert.Equal(312 - 8, geometry.Height);
    }

    [Theory]
    [InlineData(1920, 1, 1, 1)]
    [InlineData(1920, 1, 2.25, 2.25)]
    [InlineData(1368, 1.5, 2.25, 2)]
    [InlineData(800, 2, 1.5, 1)]
    public void Everything_grows_with_the_text_as_long_as_the_panel_fits(int width, double scale, double textScale, double expected)
    {
        var display = Display(new(0, 0, width, 1080), scale);
        var zoom = IslandPlacement.ZoomFor(display, textScale);
        var position = IslandPlacement.Compute(display, Metrics, 0, 8, zoom);

        Assert.Equal((expected, expected, expected * scale), (zoom, position.Zoom, position.Scale));
        Assert.True(display.WorkArea.Contains(IslandArea(position)));
        // Where the island goes was chosen by the user, and has nothing to do with the text.
        Assert.Equal(8 * scale, position.Window.Y + position.TopOf(40) * position.Scale, 1.0);
    }

    [Fact]
    public void Chosen_monitor_is_used_again_when_it_comes_back()
    {
        var primary = Display(new(0, 0, 1920, 1080), 1);
        var external = primary with { Id = "external", IsPrimary = false };

        Assert.Equal(external, IslandPlacement.Select([primary, external], "external"));
        Assert.Equal(primary, IslandPlacement.Select([primary], "external"));
        Assert.Equal(primary, IslandPlacement.Select([external, primary], null));
        Assert.Null(IslandPlacement.Select([], null));
    }

    [Fact]
    public void Compact_island_grows_with_its_content_up_to_a_limit()
    {
        Assert.Equal(168, Layout(IslandState.Compact, 30).Width);
        Assert.InRange(Layout(IslandState.TemporaryEvent, 200).Width, 270, 290);
        Assert.Equal(IslandLayout.MaximumCompactWidth, Layout(IslandState.TemporaryEvent, 2000).Width);
    }

    [Fact]
    public void Pet_and_content_never_overlap()
    {
        foreach (var state in new[] { IslandState.Compact, IslandState.TemporaryEvent, IslandState.PersistentActivity })
        {
            var geometry = Layout(state, 90);
            var left = IslandLayout.ContentLeft(state, geometry.Width, 90, Metrics);
            Assert.True(geometry.StageLeft + geometry.StageWidth <= left, state.ToString());
            Assert.True(left + 90 <= geometry.Width - IslandLayout.EdgePadding + 0.01, state.ToString());
        }
    }

    [Fact]
    public void Island_makes_room_for_a_large_pet_and_none_for_a_missing_one()
    {
        var large = IslandLayout.For(IslandState.Compact, 40, 20, Metrics with { PetHeight = 48 });
        var none = IslandLayout.For(IslandState.Compact, 40, 20, Metrics with { PetWidth = 0, PetHeight = 0 });

        Assert.Equal(61, large.Height);
        Assert.Equal((40, 0), (none.Height, none.StageWidth));
    }

    [Theory]
    [InlineData(40, 32)]
    [InlineData(40, 42.7)]
    [InlineData(48, 37)]
    [InlineData(64, 51.2)]
    public void Pet_never_touches_the_top_of_the_island(double restHeight, double petHeight)
    {
        var geometry = IslandLayout.For(IslandState.Compact, 40, 20, Metrics with { RestHeight = restHeight, PetHeight = petHeight });

        Assert.True(geometry.Ground - petHeight > 3.99, $"{geometry.Ground - petHeight}");
    }

    [Fact]
    public void Without_a_pet_the_clock_is_in_the_middle()
    {
        var alone = Metrics with { PetWidth = 0, PetHeight = 0 };

        Assert.Equal((168 - 40) / 2, IslandLayout.ContentLeft(IslandState.Compact, 168, 40, alone));
    }

    [Theory]
    [InlineData(IslandState.Hidden)]
    [InlineData(IslandState.FullscreenSuppressed)]
    public void Hidden_states_are_fully_transparent(IslandState state) => Assert.Equal(0, Layout(state, 0).Opacity);

    [Fact]
    public void Geometry_survives_the_round_trip_through_the_animator()
    {
        var geometry = Layout(IslandState.Expanded, 0, 300);

        Assert.Equal(geometry, IslandGeometry.FromArray(geometry.ToArray()));
    }

    private static IslandGeometry Layout(IslandState state, double width, double height = 20) =>
        IslandLayout.For(state, width, height, Metrics);

    /// <summary>What the island may cover: its window without the transparent margin.</summary>
    private static PixelRect IslandArea(IslandPosition position)
    {
        var margin = (int)Math.Round(IslandPosition.Margin * position.Scale);
        var window = position.Window;
        return new(window.X + margin, window.Y + margin, window.Width - 2 * margin, window.Height - 2 * margin);
    }

    private static DisplayInfo Display(PixelRect bounds, double scale) =>
        new("primary", "Primary", bounds, bounds with { Height = bounds.Height - 48 * (int)scale }, scale, true);
}
