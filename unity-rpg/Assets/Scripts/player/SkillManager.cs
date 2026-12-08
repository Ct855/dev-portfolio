using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class SkillManager : MonoBehaviour
{
   public static SkillManager instance;

    public CloneSkill clone {  get; private set; }
    public ThrowSwordSkill sword {  get; private set; }
    private void Awake()
    {
        instance = this;
    }
    private void Start()
    {
        clone = GetComponent<CloneSkill>();
        sword = GetComponent<ThrowSwordSkill>();
    }
}
