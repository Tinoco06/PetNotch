using PetNotch.Core.Threading;

namespace PetNotch.Core.Island;

/// <summary>While on, only important events appear and the pet stays calm.</summary>
public sealed class FocusMode(IUiDispatcher ui) : StateValue<bool>(ui, false)
{
    public void Toggle() => Value = !Value;
}
