namespace PetNotch.Core.Island;

/// <summary>Shape of the island and of the strip where the pet lives, in device-independent units.</summary>
/// <param name="Ground">Distance from the top of the island to the line the pet stands on.</param>
public readonly record struct IslandGeometry(
    double Width, double Height, double Radius, double Opacity, double StageLeft, double StageWidth, double Ground)
{
    public double[] ToArray() => [Width, Height, Radius, Opacity, StageLeft, StageWidth, Ground];

    public static IslandGeometry FromArray(double[] v) => new(v[0], v[1], v[2], Math.Clamp(v[3], 0, 1), v[4], v[5], v[6]);
}

/// <summary>Sizes chosen by the user or required by the pet.</summary>
/// <param name="PetWidth">Zero when there is no pet to make room for.</param>
/// <param name="MaximumHeight">Room for the panel on this monitor.</param>
public readonly record struct IslandMetrics(
    double RestWidth, double RestHeight, double PetWidth, double PetHeight, double MaximumHeight = IslandLayout.MaximumExpandedHeight);

/// <summary>Computes the geometry of every state.</summary>
public static class IslandLayout
{
    public const double ExpandedWidth = 456;
    public const double HeaderHeight = 60;
    public const double MaximumExpandedHeight = 520;
    public const double MaximumCompactWidth = 400;

    /// <summary>Space on both sides, where the corners curve.</summary>
    public const double EdgePadding = 14;

    private const double StageGap = 8;
    private const double PetHeadroom = 4;
    private const double ExpandedRadius = 28;
    private const double ExpandedStageLeft = 118;
    private const double ExpandedStageWidth = 132;

    /// <param name="contentWidth">Width wanted by what the island shows, without the pet.</param>
    public static IslandGeometry For(IslandState state, double contentWidth, double contentHeight, IslandMetrics metrics)
    {
        var restHeight = RestingHeight(metrics);
        return state switch
        {
            IslandState.Expanded => new(
                ExpandedWidth, Math.Min(contentHeight, metrics.MaximumHeight), ExpandedRadius, 1,
                ExpandedStageLeft, ExpandedStageWidth, HeaderHeight - 8),
            IslandState.Minimized => new(72, 7, 3.5, 1, 36, 0, 7),
            IslandState.Hidden or IslandState.FullscreenSuppressed => new(72, 7, 3.5, 0, 36, 0, 7),
            IslandState.Idle => Rest(Math.Max(metrics.PetWidth * 3, metrics.RestWidth * 0.6), restHeight, metrics.PetWidth),
            _ => Pill(state, contentWidth, contentHeight, restHeight, metrics),
        };
    }

    /// <summary>The height chosen by the user, or more if the pet is taller.</summary>
    public static double RestingHeight(IslandMetrics metrics)
    {
        if (metrics.PetHeight == 0) return metrics.RestHeight;
        var ground = metrics.PetHeight + PetHeadroom;
        var height = Math.Max(metrics.RestHeight, ground + GroundInset(0));
        return Math.Max(height, ground + GroundInset(height));
    }

    /// <summary>Left edge of the content. At rest it goes to the right, to leave the pet as much room as possible.</summary>
    public static double ContentLeft(IslandState state, double islandWidth, double contentWidth, IslandMetrics metrics) => state switch
    {
        IslandState.Expanded => 0,
        IslandState.Compact when metrics.PetWidth == 0 => (islandWidth - contentWidth) / 2,
        IslandState.Compact => islandWidth - EdgePadding - contentWidth,
        _ => ReservedForPet(metrics),
    };

    /// <summary>Widest content that fits beside the pet.</summary>
    public static double MaximumContentWidth(IslandMetrics metrics) => MaximumCompactWidth - ReservedForPet(metrics) - EdgePadding;

    /// <summary>Space under the ground line. The wide corners of a tall island would cut a lower one.</summary>
    private static double GroundInset(double height) => height > 47 ? 9 : 6;

    private static double ReservedForPet(IslandMetrics metrics) => EdgePadding + (metrics.PetWidth > 0 ? metrics.PetWidth + StageGap : 0);

    private static IslandGeometry Pill(
        IslandState state, double contentWidth, double contentHeight, double restHeight, IslandMetrics metrics)
    {
        var height = Math.Max(restHeight, contentHeight);
        var needed = ReservedForPet(metrics) + contentWidth + EdgePadding;
        var width = Math.Clamp(needed, state == IslandState.Compact ? metrics.RestWidth : 0, MaximumCompactWidth);
        // At rest the pet may use whatever the clock leaves free.
        var stage = state == IslandState.Compact && metrics.PetWidth > 0
            ? width - contentWidth - EdgePadding * 2 - StageGap
            : metrics.PetWidth;
        return new(width, height, Math.Min(height / 2, ExpandedRadius), 1, EdgePadding, stage, height - GroundInset(height));
    }

    private static IslandGeometry Rest(double width, double height, double petWidth) =>
        new(width, height, height / 2, 1, EdgePadding, petWidth > 0 ? width - EdgePadding * 2 : 0, height - GroundInset(height));
}
