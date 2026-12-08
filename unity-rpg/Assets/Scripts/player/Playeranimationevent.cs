using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class Playeranimationevent : MonoBehaviour
{
    private player Player;
    
    // Start is called before the first frame update
    void Start()
    {
        Player = GetComponentInParent<player>();
    }
    private void AttackOver()
    {
        Player.AttackOver();
        Debug.Log("attackover");
    }
    private void AttackTrigger()
    {
        if (Player == null) return;
        Player.AttackTrigger();
        Debug.Log("attack trigger");
    }
    private void CounterAttackOver()
    {
        Player.CounterAttackOver();
    }
    private void ThrowSword()
    {
       SkillManager.instance.sword.createSword();
    }
    // Update is called once per frame
    void Update()
    {
        
    }
}
