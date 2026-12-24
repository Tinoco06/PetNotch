using System.Windows.Threading;
using PetNotch.Core.Threading;

namespace PetNotch.UI.Threading;

public sealed class WpfDispatcher(Dispatcher dispatcher) : IUiDispatcher
{
    public bool CheckAccess() => dispatcher.CheckAccess();
    public void Post(Action action) => dispatcher.BeginInvoke(action);
}
