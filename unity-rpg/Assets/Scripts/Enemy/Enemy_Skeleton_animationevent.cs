using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class Enemy_Skeleton_animationevent : MonoBehaviour
{
    private Enemy_Skeleton skeleton;
    void Start()
    {
       skeleton =  GetComponentInParent<Enemy_Skeleton>();
    }

    // Update is called once per frame
    void Update()
    {
        
    }
    private void AttackTrigger()
    {
        skeleton.AttackTrigger();
    }
   private void opencounterattackwindow()
    {
        skeleton.OpenCounterAttackWindow();
    }
    private void closecounterattackwindow()
    {
        skeleton.CloseCounterAttackWindow();
    }
}
