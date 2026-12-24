using PetNotch.Core.Threading;

namespace PetNotch.Core.Settings;

public interface ISettingsService : IStateSource<PetNotchSettings>
{
    void Update(Func<PetNotchSettings, PetNotchSettings> change);
    void Reset();
}
