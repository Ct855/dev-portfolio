using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class AttackStateBehaviour : StateMachineBehaviour
{
    public override void OnStateExit(Animator animator, AnimatorStateInfo stateInfo, int layerIndex)
    {
        // Àë¿ª Attack ×´Ì¬Ê±Ö´ÐÐ
        var entity = animator.GetComponentInParent<Entity>();
        if (entity != null)
        {
            entity.AttackOver();
        }
    }
}